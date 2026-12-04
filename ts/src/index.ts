import { readFileSync } from "node:fs";

export type Width = "long" | "short" | "narrow";
export type Status = "verified" | "imported" | "draft" | "missing";
export type Features = Record<string, string | null | undefined>;
export type Field = "value" | "display_name";

export interface Identity {
  unit: string;
  prefix?: string | null;
  power?: number | string | null;
}

export interface Expression {
  numerator: Identity[];
  denominator: Identity[];
}

export interface Source {
  corpus: string;
  release?: string;
  id?: string;
  pattern?: string;
  lang?: string;
}

export interface LocalizedForm {
  identity: Identity;
  locale: string;
  width: Width;
  features?: Features;
  value?: string | null;
  display_name?: string | null;
  status: Status;
  source: Source;
}

export interface LocalizedQuantityForm {
  quantity: string;
  locale: string;
  width: Width;
  features?: Features;
  value?: string | null;
  display_name?: string | null;
  status: Status;
  source: Source;
}

export interface CompositionRules {
  locale: string;
  product: { separator: string | null };
  quotient: { pattern: string; order: "numerator_first" | "denominator_first" };
  power: Record<string, string>;
  number_unit_space: string;
}

export interface FormatVector {
  identity: Identity;
  number: string;
  plural_category: string;
  locale: string;
  width: string;
  expected: string;
}

export interface DisplayNameVector {
  identity: Identity;
  locale: string;
  width: string;
  features?: Features;
  symbol?: string;
  expected: string;
}

export interface QuantityVector {
  quantity: string;
  locale: string;
  width?: string;
  expected: string;
}

export interface CompositionVector {
  expression: Expression;
  number?: string | null;
  locale: string;
  width: string;
  expected: string;
}

export interface FallbackVector {
  identity: Identity;
  number?: string;
  plural_category?: string;
  locale: string;
  width: string;
  symbol?: string;
  expected: string;
}

export interface MissingVector {
  operation: "display_name" | "format" | "quantity_name" | "composition";
  identity?: Identity;
  quantity?: string;
  number?: string;
  plural_category?: string;
  locale: string;
  width?: string;
  error: "MissingForm";
}

export interface Vectors {
  format: FormatVector[];
  display_name: DisplayNameVector[];
  quantity_name: QuantityVector[];
  composition: CompositionVector[];
  fallback: FallbackVector[];
  missing: MissingVector[];
}

export interface CorpusData {
  schema_version: string;
  corpus_version: string;
  forms: LocalizedForm[];
  quantity_forms: LocalizedQuantityForm[];
  composition: CompositionRules[];
  locale_chain: Record<string, string[]>;
  vectors: Vectors;
}

export class MissingForm extends Error {
  readonly identity: string;
  readonly locale: string;
  readonly width: string;

  constructor(subject: string, locale: string, width: string) {
    super(`no localized form for ${subject} in ${locale} (${width})`);
    this.name = "MissingForm";
    this.identity = subject;
    this.locale = locale;
    this.width = width;
  }
}

function normalizePower(power?: number | string | null): number | string {
  if (power === undefined || power === null) return 1;
  const text = String(power);
  return /^\d+$/.test(text) ? Number(text) : text;
}

export function identityKey(identity: Identity): string {
  const parts: string[] = [];
  if (identity.prefix) parts.push(`${identity.prefix}*`);
  parts.push(identity.unit);
  const power = normalizePower(identity.power);
  if (power !== 1) parts.push(`^${power}`);
  return parts.join("");
}

function sameIdentity(a: Identity, b: Identity): boolean {
  return identityKey(a) === identityKey(b);
}

// A requested feature must be carried by the form with the same value.
function featuresMatch(form: Features | undefined, requested: Features): boolean {
  return Object.entries(requested).every(([key, value]) => {
    if (value === undefined || value === null) return true;
    return form !== undefined && key in form && String(form[key]) === String(value);
  });
}

function fieldPresent(form: LocalizedForm, field?: Field): boolean {
  if (field === "value") return form.value !== undefined && form.value !== null;
  if (field === "display_name") return form.display_name !== undefined && form.display_name !== null;
  return true;
}

export class Corpus {
  readonly schemaVersion: string;
  readonly corpusVersion: string;
  readonly forms: LocalizedForm[];
  readonly quantityForms: LocalizedQuantityForm[];
  readonly vectors: Vectors;
  private readonly composition: Map<string, CompositionRules>;
  private readonly localeChain: Record<string, string[]>;

  constructor(data: CorpusData) {
    this.schemaVersion = data.schema_version;
    this.corpusVersion = data.corpus_version;
    this.forms = data.forms;
    this.quantityForms = data.quantity_forms;
    this.vectors = data.vectors;
    this.composition = new Map(data.composition.map((rule) => [rule.locale, rule]));
    this.localeChain = data.locale_chain;
  }

  static load(path: string): Corpus {
    return new Corpus(JSON.parse(readFileSync(path, "utf8")) as CorpusData);
  }

  form(identity: Identity, locale: string, width: string, features: Features = {},
       field?: Field): LocalizedForm | undefined {
    return this.forms.find((form) =>
      sameIdentity(form.identity, identity) &&
      form.locale === locale &&
      form.width === width &&
      featuresMatch(form.features, features) &&
      fieldPresent(form, field));
  }

  quantityForm(quantity: string, locale: string, width: string): LocalizedQuantityForm | undefined {
    return this.quantityForms.find((form) =>
      form.quantity === quantity && form.locale === locale && form.width === width);
  }

  compositionFor(locale: string): CompositionRules | undefined {
    return this.composition.get(locale);
  }

  chain(locale: string): string[] {
    return [locale, ...(this.localeChain[locale] ?? [])];
  }
}

export type PluralCategorySource = (
  number: number | string,
  locale: string,
  type?: string,
) => string;

// The locale-data provider contract: a provider supplies data only;
// selection and composition belong to the Formatter.
export class Provider {
  constructor(private readonly corpus: Corpus,
              private readonly pluralSource?: PluralCategorySource) {}

  pluralCategory(number: number | string, locale: string, type = "cardinal"): string {
    if (!this.pluralSource) {
      throw new Error("no plural-category source configured");
    }
    return this.pluralSource(number, locale, type);
  }

  localeChain(locale: string): string[] {
    return this.corpus.chain(locale);
  }

  localizedUnitForms(identity: Identity, locale: string, width: Width | string = "long"): LocalizedForm[] {
    const wanted = String(width);
    return this.corpus.forms.filter((form) =>
      sameIdentity(form.identity, identity) && form.locale === locale && form.width === wanted);
  }

  localizedQuantityForms(quantity: string, locale: string): LocalizedQuantityForm[] {
    return this.corpus.quantityForms.filter((form) =>
      form.quantity === quantity && form.locale === locale);
  }
}

export class Formatter {
  constructor(private readonly corpus: Corpus) {}

  displayName(identity: Identity, locale: string, width: Width | string = "long",
              features: Features = {}, symbol?: string | null): string {
    width = String(width);
    const requestedSets = Object.keys(features).length > 0 ? [features, {}] : [{}];
    for (const requested of requestedSets) {
      for (const candidate of this.corpus.chain(locale)) {
        const form = this.corpus.form(identity, candidate, width, requested, "display_name");
        if (form?.display_name) return form.display_name;
      }
    }

    const power = normalizePower(identity.power);
    if (power !== 1) {
      const base: Identity = { unit: identity.unit, prefix: identity.prefix };
      const baseName = this.tryDisplayName(base, locale, width, features);
      if (baseName !== null) return this.powerName(baseName, power, locale);
    }

    if (symbol) return symbol;
    throw new MissingForm(identityKey(identity), locale, width);
  }

  format(identity: Identity, number: string, pluralCategory: string, locale: string,
         width: Width | string = "long", features: Features = {},
         symbol?: string | null): string {
    width = String(width);
    const requested = { ...features, plural_category: pluralCategory };
    for (const candidate of this.corpus.chain(locale)) {
      const form = this.corpus.form(identity, candidate, width, requested, "value");
      if (form?.value) return this.substitute(form.value, number, locale);
    }

    if (symbol) return `${number}${this.numberSpace(locale)}${symbol}`;
    throw new MissingForm(identityKey(identity), locale, width);
  }

  quantityName(quantity: string, locale: string, width: Width | string = "long"): string {
    width = String(width);
    for (const candidate of this.corpus.chain(locale)) {
      const form = this.corpus.quantityForm(quantity, candidate, width);
      if (form) return form.display_name ?? form.value ?? "";
    }
    throw new MissingForm(quantity, locale, width);
  }

  formatExpression(expression: Expression, number: string | null, locale: string,
                   width: Width | string = "long", symbols: Record<string, string> = {}): string {
    width = String(width);
    const rule = this.compositionRule(locale);
    if (!rule) throw new MissingForm("expression", locale, width);

    const separator = rule.product.separator ?? "";
    const numerator = expression.numerator
      .map((identity) => this.displayName(identity, locale, width, {}, symbols[identityKey(identity)]))
      .join(separator);
    const denominator = expression.denominator
      .map((identity) => this.displayName(identity, locale, width, { plural_category: "one" },
                                            symbols[identityKey(identity)]))
      .join(separator);

    const text = rule.quotient.order === "numerator_first"
      ? rule.quotient.pattern.replace("{0}", numerator).replace("{1}", denominator)
      : rule.quotient.pattern.replace("{1}", denominator).replace("{0}", numerator);

    return number === null ? text : `${number}${rule.number_unit_space}${text}`;
  }

  private tryDisplayName(identity: Identity, locale: string, width: string,
                         features: Features): string | null {
    try {
      return this.displayName(identity, locale, width, features);
    } catch (error) {
      if (error instanceof MissingForm) return null;
      throw error;
    }
  }

  private substitute(value: string, number: string, locale: string): string {
    return value.includes("{0}") ? value.replace("{0}", number)
      : `${number}${this.numberSpace(locale)}${value}`;
  }

  private powerName(base: string, power: number | string, locale: string): string {
    const rule = this.compositionRule(locale);
    const key = String(power);
    const pattern = rule?.power[key] ?? rule?.power["n"] ?? "{0}^{1}";
    return pattern.replace("{0}", base).replace("{1}", key);
  }

  private numberSpace(locale: string): string {
    return this.compositionRule(locale)?.number_unit_space ?? " ";
  }

  private compositionRule(locale: string): CompositionRules | undefined {
    for (const candidate of this.corpus.chain(locale)) {
      const rule = this.corpus.compositionFor(candidate);
      if (rule) return rule;
    }
    return undefined;
  }
}
