const test = require("node:test");
const assert = require("node:assert/strict");
const { becameSatisfied, wasPublished } = require("./notification_events");

test("publication notifications require a transition into published", () => {
  assert.equal(wasPublished(undefined, { isPublished: true }), true);
  assert.equal(
    wasPublished({ isPublished: true }, { isPublished: true }),
    false,
  );
  assert.equal(wasPublished({ isPublished: false }, { isPublished: false }), false);
});

test("satisfaction notifications require a valid target crossing", () => {
  assert.equal(
    becameSatisfied(
      { targetQuantity: 10, receivedQuantity: 9 },
      { targetQuantity: 10, receivedQuantity: 10 },
    ),
    true,
  );
  assert.equal(
    becameSatisfied(
      { targetQuantity: 10, receivedQuantity: 10 },
      { targetQuantity: 10, receivedQuantity: 12 },
    ),
    false,
  );
  assert.equal(
    becameSatisfied(
      { targetQuantity: 10, receivedQuantity: 2 },
      { targetQuantity: 0, receivedQuantity: 0 },
    ),
    false,
  );
});
