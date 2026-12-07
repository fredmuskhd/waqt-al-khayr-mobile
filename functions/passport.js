const badgeDefinitions = Object.freeze([
  Object.freeze({ id: "first_step", threshold: 1, actionLabel: "action" }),
  Object.freeze({ id: "generous_heart", threshold: 5, actionLabel: "actions" }),
  Object.freeze({ id: "committed", threshold: 10, actionLabel: "actions" }),
  Object.freeze({
    id: "hands_in_action",
    threshold: 1,
    actionLabel: "présence bénévole",
  }),
]);

function earnedBadges({
  donationCount,
  completedCommitmentCount,
  attendanceCount,
}) {
  const totalActions =
    donationCount + completedCommitmentCount + attendanceCount;
  return badgeDefinitions
    .map((badge) => ({
      ...badge,
      progress: badge.id === "hands_in_action" ? attendanceCount : totalActions,
    }))
    .filter((badge) => badge.progress >= badge.threshold);
}

module.exports = { badgeDefinitions, earnedBadges };
