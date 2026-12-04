import assert from "node:assert/strict";
import { test } from "node:test";
import { Corpus, Formatter, MissingForm, type Identity } from "../src/index.ts";

const corpus = Corpus.load(new URL("../../conformance/index.json", import.meta.url).pathname);
const formatter = new Formatter(corpus);
const kilometer: Identity = { unit: "u:meter", prefix: "p:kilo" };
const hour: Identity = { unit: "u:hour" };

test("selects the pluralized pattern", () => {
  assert.equal(formatter.format(kilometer, "2", "other", "fr"), "2 kilomètres");
  assert.equal(formatter.format(kilometer, "21", "one", "ru"), "21 километр");
  assert.equal(formatter.format(kilometer, "5", "many", "ru"), "5 километров");
});

test("returns the bare display name", () => {
  assert.equal(formatter.displayName(kilometer, "en"), "kilometers");
});

test("falls back along the locale chain", () => {
  assert.equal(formatter.format(kilometer, "2", "other", "fr-CA"), "2 kilomètres");
});

test("composes a quotient", () => {
  const expression = { numerator: [kilometer], denominator: [hour] };
  assert.equal(formatter.formatExpression(expression, "5", "en"), "5 kilometers per hour");
  assert.equal(formatter.formatExpression(expression, "5", "fr"), "5 kilomètres par heure");
});

test("raises an explicit missing-form error", () => {
  assert.throws(() => formatter.displayName({ unit: "u:parsec" }, "en"), MissingForm);
});
