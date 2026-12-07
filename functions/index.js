const admin = require("firebase-admin");
const { onDocumentWritten } = require("firebase-functions/v2/firestore");
const { earnedBadges } = require("./passport");
const { createNotificationTriggers } = require("./notifications");

admin.initializeApp();
const firestore = admin.firestore();
const completedStatuses = new Set([
  "completed",
  "fulfilled",
  "received",
  "confirmed",
  "approved",
]);

async function findUserDocuments(collectionName, userId, userFields) {
  const snapshots = await Promise.all(
    userFields.map((field) =>
      firestore.collection(collectionName).where(field, "==", userId).get(),
    ),
  );
  const unique = new Map();
  for (const snapshot of snapshots) {
    for (const document of snapshot.docs) unique.set(document.id, document);
  }
  return [...unique.values()];
}

function completedCommitments(documents) {
  return documents.filter((document) => {
    const data = document.data();
    return (
      data.type === "donation" &&
      completedStatuses.has(String(data.status || "").toLowerCase())
    );
  });
}

function attendedSessions(documents) {
  return documents.filter((document) =>
    ["checkedIn", "checkedOut"].includes(
      String(document.data().status || ""),
    ),
  );
}

async function updatePassport(userId) {
  const [donations, commitments, attendance] = await Promise.all([
    findUserDocuments("donations", userId, ["userId", "donorId"]),
    findUserDocuments("commitments", userId, ["userId", "donorId"]),
    findUserDocuments("attendance", userId, ["userId", "volunteerId"]),
  ]);
  const awards = earnedBadges({
    donationCount: donations.length,
    completedCommitmentCount: completedCommitments(commitments).length,
    attendanceCount: attendedSessions(attendance).length,
  });

  for (const award of awards) {
    const reference = firestore
      .collection("user_badges")
      .doc(`${userId}_${award.id}`);
    await firestore.runTransaction(async (transaction) => {
      const current = await transaction.get(reference);
      if (current.exists) return;
      transaction.create(reference, {
        userId,
        badgeId: award.id,
        progress: award.progress,
        threshold: award.threshold,
        awardedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    });
  }
}

function affectedUserIds(event) {
  const ids = new Set();
  for (const data of [event.data?.before?.data(), event.data?.after?.data()]) {
    if (!data) continue;
    for (const field of ["userId", "donorId", "volunteerId"]) {
      if (typeof data[field] === "string" && data[field].length > 0) {
        ids.add(data[field]);
      }
    }
  }
  return [...ids];
}

function passportTrigger(document) {
  return onDocumentWritten(document, async (event) => {
    await Promise.all(affectedUserIds(event).map(updatePassport));
  });
}

exports.updatePassportForDonations = passportTrigger("donations/{donationId}");
exports.updatePassportForCommitments = passportTrigger(
  "commitments/{commitmentId}",
);
exports.updatePassportForAttendance = passportTrigger("attendance/{attendanceId}");

Object.assign(
  exports,
  createNotificationTriggers({ admin, firestore }),
);
