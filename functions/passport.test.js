const test = require("node:test");
const assert = require("node:assert/strict");
const { earnedBadges } = require("./passport");

test("awards action badges at each earned threshold", () => {
  const awards = earnedBadges({
    donationCount: 2,
    completedCommitmentCount: 3,
    attendanceCount: 0,
  });

  assert.deepEqual(
    awards.map(({ id }) => id),
    ["first_step", "generous_heart"],
  );
});

test("volunteer badge requires attendance and ten actions remain locked", () => {
  const awards = earnedBadges({
    donationCount: 0,
    completedCommitmentCount: 0,
    attendanceCount: 1,
  });

  assert.deepEqual(
    awards.map(({ id }) => id),
    ["first_step", "hands_in_action"],
  );
});
