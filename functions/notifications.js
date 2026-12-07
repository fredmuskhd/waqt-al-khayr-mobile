const crypto = require("node:crypto");
const { onDocumentWritten } = require("firebase-functions/v2/firestore");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { becameSatisfied, wasPublished } = require("./notification_events");

const reminderWindowMs = 2 * 60 * 60 * 1000;

function notificationDocumentId(eventKey, userId) {
  return crypto
    .createHash("sha256")
    .update(`${eventKey}:${userId}`)
    .digest("hex");
}

function createNotificationTriggers({ admin, firestore }) {
  async function sendNotifications({
    userIds,
    category,
    title,
    body,
    route,
    referenceId,
    scheduledFor,
  }) {
    const uniqueUserIds = [...new Set(userIds.filter(Boolean))];
    for (let start = 0; start < uniqueUserIds.length; start += 400) {
      const recipients = uniqueUserIds.slice(start, start + 400);
      const preferences = await Promise.all(
        recipients.map((userId) =>
          firestore.collection("notification_preferences").doc(userId).get(),
        ),
      );
      const writes = [];
      for (let index = 0; index < recipients.length; index += 1) {
        const userId = recipients[index];
        const enabled = preferences[index].data()?.[category];
        if (enabled === false) continue;

        const eventKey = `${referenceId}:${category}`;
        const reference = firestore
          .collection("notifications")
          .doc(notificationDocumentId(eventKey, userId));
        const notification = {
          userId,
          title,
          body,
          category,
          route,
          referenceId,
          isRead: false,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
          ...(scheduledFor
            ? {
                scheduledFor: admin.firestore.Timestamp.fromDate(
                  scheduledFor,
                ),
              }
            : {}),
        };
        writes.push(
          firestore.runTransaction(async (transaction) => {
            const existing = await transaction.get(reference);
            if (existing.exists) return;
            transaction.create(reference, notification);
          }),
        );
      }
      await Promise.all(writes);
    }
  }

  async function campaignFavoriteUserIds(campaignId) {
    const favorites = await firestore
      .collection("favorites")
      .where("campaignId", "==", campaignId)
      .get();
    return favorites.docs
      .map((document) => document.data().userId)
      .filter((userId) => typeof userId === "string" && userId.length > 0);
  }

  const notifyPublishedCampaign = onDocumentWritten(
    "campaigns/{campaignId}",
    async (event) => {
      const before = event.data?.before?.data();
      const after = event.data?.after?.data();
      if (!wasPublished(before, after)) return;
      const campaignId = event.params.campaignId;
      await sendNotifications({
        userIds: await campaignFavoriteUserIds(campaignId),
        category: "campaign",
        title: "Nouvelle campagne",
        body: "Une campagne que vous suivez vient d’être publiée.",
        route: `/campaigns/${campaignId}`,
        referenceId: campaignId,
      });
    },
  );

  const notifyPublishedPost = onDocumentWritten(
    "posts/{postId}",
    async (event) => {
      const before = event.data?.before?.data();
      const after = event.data?.after?.data();
      if (!wasPublished(before, after)) return;
      const users = await firestore.collection("users").get();
      await sendNotifications({
        userIds: users.docs.map((document) => document.id),
        category: "news",
        title: after.title || "Nouvelle actualité",
        body: "Une nouvelle information de la communauté est disponible.",
        route: `/posts/${event.params.postId}`,
        referenceId: event.params.postId,
      });
    },
  );

  const notifySatisfiedNeed = onDocumentWritten(
    "needs/{needId}",
    async (event) => {
      const before = event.data?.before?.data();
      const after = event.data?.after?.data();
      if (!becameSatisfied(before, after)) return;
      const commitments = await firestore
        .collection("commitments")
        .where("needId", "==", event.params.needId)
        .get();
      const userIds = commitments.docs
        .filter((document) => document.data().type === "donation")
        .map((document) => document.data().userId);
      await sendNotifications({
        userIds,
        category: "campaign",
        title: "Besoin satisfait",
        body: "Le besoin auquel vous avez contribué vient d’être satisfait.",
        route: `/campaigns/${after.campaignId}`,
        referenceId: event.params.needId,
      });
    },
  );

  const notifyCampaignEndingSoon = onSchedule(
    "every 60 minutes",
    async () => {
      const now = new Date();
      const campaigns = await firestore
        .collection("campaigns")
        .where("isPublished", "==", true)
        .get();
      for (const campaign of campaigns.docs) {
        const data = campaign.data();
        const endDate = data.endDate?.toDate?.();
        if (!endDate || endDate <= now) continue;
        const userIds = await campaignFavoriteUserIds(campaign.id);
        const recipients = await Promise.all(
          [...new Set(userIds)].map(async (userId) => {
            const preferences = await firestore
              .collection("user_preferences")
              .doc(userId)
              .get();
            const hours =
              preferences.data()?.campaignReminderHoursBefore ?? 24;
            const reminderAt = new Date(endDate.getTime() - hours * 60 * 60 * 1000);
            return reminderAt.getTime() <= now.getTime() + 60 * 60 * 1000 &&
              reminderAt.getTime() > now.getTime() - reminderWindowMs
              ? { userId, reminderAt }
              : null;
          }),
        );
        for (const recipient of recipients) {
          if (!recipient) continue;
          await sendNotifications({
            userIds: [recipient.userId],
            category: "campaign",
            title: "Campagne bientôt terminée",
            body: `La campagne « ${data.title || "solidaire"} » se termine bientôt.`,
            route: `/campaigns/${campaign.id}`,
            referenceId: `${campaign.id}:ending-soon`,
            scheduledFor: recipient.reminderAt,
          });
        }
      }
    },
  );

  return {
    notifyCampaignEndingSoon,
    notifyPublishedCampaign,
    notifyPublishedPost,
    notifySatisfiedNeed,
  };
}

module.exports = { createNotificationTriggers };
