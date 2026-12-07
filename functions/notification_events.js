function wasPublished(before, after) {
  return after?.isPublished === true && before?.isPublished !== true;
}

function becameSatisfied(before, after) {
  return !isSatisfied(before) && isSatisfied(after);
}

function isSatisfied(need) {
  if (!need || typeof need.targetQuantity !== "number") return false;
  const received = need.receivedQuantity;
  return (
    Number.isFinite(need.targetQuantity) &&
    need.targetQuantity > 0 &&
    typeof received === "number" &&
    Number.isFinite(received) &&
    received >= need.targetQuantity
  );
}

module.exports = { becameSatisfied, wasPublished };
