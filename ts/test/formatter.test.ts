import assert from "node:assert/strict";
import { test } from "node:test";
import { Corpus, Formatter, MissingForm, Provider, type Identity } from "../src/index.ts";

const corpus = Corpus.load(new URL("../../conformance/index.json", import.meta.url).pathname);
const formatter = new Formatter(corpus);

test("replays every format vector", () => {
  for (const vector of corpus.vectors.format) {
    assert.equal(
      formatter.format(vector.identity, vector.number, vector.plural_category,
                       vector.locale, vector.width),
      vector.expected,
      JSON.stringify(vector));
  }
});

test("replays every display-name vector", () => {
  for (const vector of corpus.vectors.display_name) {
    assert.equal(
      formatter.displayName(vector.identity, vector.locale, vector.width,
                            vector.features ?? {}, vector.symbol),
      vector.expected,
      JSON.stringify(vector));
  }
});

test("replays every quantity-name vector", () => {
  for (const vector of corpus.vectors.quantity_name) {
    assert.equal(formatter.quantityName(vector.quantity, vector.locale, vector.width ?? "long"),
                 vector.expected, JSON.stringify(vector));
  }
});

test("replays every composition vector", () => {
  for (const vector of corpus.vectors.composition) {
    assert.equal(
      formatter.formatExpression(vector.expression, vector.number ?? null, vector.locale,
                                 vector.width),
      vector.expected,
      JSON.stringify(vector));
  }
});

test("replays every fallback vector", () => {
  for (const vector of corpus.vectors.fallback) {
    assert.equal(
      formatter.format(vector.identity, vector.number ?? "", vector.plural_category ?? "other",
                       vector.locale, vector.width, {}, vector.symbol),
      vector.expected,
      JSON.stringify(vector));
  }
});

test("raises MissingForm for every missing vector", () => {
  for (const vector of corpus.vectors.missing) {
    const call = () => {
      switch (vector.operation) {
        case "display_name":
          return formatter.displayName(vector.identity!, vector.locale, vector.width ?? "long");
        case "format":
          return formatter.format(vector.identity!, vector.number ?? "",
                                  vector.plural_category ?? "other", vector.locale,
                                  vector.width ?? "long");
        case "quantity_name":
          return formatter.quantityName(vector.quantity!, vector.locale, vector.width ?? "long");
        case "composition":
          return formatter.formatExpression({ numerator: [], denominator: [] }, null,
                                            vector.locale, vector.width ?? "long");
      }
    };
    assert.throws(call, MissingForm, JSON.stringify(vector));
  }
});

test("reports the missing subject in the error", () => {
  const identity: Identity = { unit: "u:parsec" };
  assert.throws(() => formatter.displayName(identity, "en"),
                (error: unknown) => error instanceof MissingForm &&
                  /no localized form for u:parsec/.test(error.message));
});

test("the provider supplies data only", () => {
  const provider = new Provider(corpus, (number, locale) => `${locale}:${number}`);
  const kilometer: Identity = { unit: "u:meter", prefix: "p:kilo" };

  assert.deepEqual(provider.localeChain("fr-CA"), ["fr-CA", "fr"]);
  assert.ok(provider.localizedUnitForms(kilometer, "fr")
    .some((form) => form.value === "{0} kilomètre"));
  assert.deepEqual(provider.localizedQuantityForms("q:length", "fr").map((form) => form.display_name),
                   ["longueur"]);
  assert.deepEqual(provider.localizedQuantityForms("q:luminosity", "en"), []);
  assert.equal(provider.pluralCategory(2, "fr"), "fr:2");
  assert.throws(() => new Provider(corpus).pluralCategory(2, "fr"),
                /no plural-category source/);
});
