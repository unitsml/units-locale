import { readFileSync } from "node:fs";

export interface Identity {
  unit: string;
  prefix?: string | null;
  power?: number | string;
}

export interface Expression {
  numerator: Identity[];
  denominator: Identity[];
}

export interface LocalizedForm {
  identity: Identity;
  locale: string;
  width: "long" | "short" | "narrow";
  features?: { plural_category?: string; case?: string | null; gender?: string | null; definiteness?: string | null };
  value?: string | null;
  display_name?: string | null;
  status: "verified" | "imported" | "draft" | "missing";
  source: { corpus: string; release?: string; id?: string; pattern?: string; lang?: string };
}

export interface CompositionRules {
  locale: string;
  product: { separator: string | null };
  quotient: { pattern: string; order: "numerator_first" | "denominator_first" };
  power: Record<string, string>;
}

export interface CorpusData {
  schema_version: string;
  corpus_version: string;
  forms: LocalizedForm[];
  composition: CompositionRules[];
  locale_chain: Record<string, string[]>;
}

export class MissingForm extends Error {
  constructor(identity: string, locale: string, width: string) {
    super(`no localized form for ${identity} in ${locale} (${width})`);
    this.name = "MissingForm";
  }
}

function identityKey(identity: Identity): string {
  const parts: string[] = [];
  if (identity.prefix) parts.push(`${identity.prefix}*`);
  parts.push(identity.unit);
  if (identity.power !== undefined && identity.power !== 1) parts.push(`^${identity.power}`);
  return parts.join("");
}

function sameIdentity(a: Identity, b: Identity): boolean {
  return identityKey(a) === identityKey(b);
}

export class Corpus {
  readonly schemaVersion: string;
  readonly corpusVersion: string;
  readonly forms: LocalizedForm[];
  private readonly composition: Map<string, CompositionRules>;
  private readonly localeChain: Record<string, string[]>;

  constructor(data: CorpusData) {
    this.schemaVersion = data.schema_version;
    this.corpusVersion = data.corpus_version;
    this.forms = data.forms;
    this.composition = new Map(data.composition.map((rule) => [rule.locale, rule]));
    this.localeChain = data.locale_chain;
  }

  static load(path: string): Corpus {
    return new Corpus(JSON.parse(readFileSync(path, "utf8")) as CorpusData);
  }

  form(identity: Identity, locale: string, width: string, pluralCategory?: string): LocalizedForm | undefined {
    return this.forms.find((form) =>
      sameIdentity(form.identity, identity) &&
      form.locale === locale &&
      form.width === width &&
      (pluralCategory === undefined || form.features?.plural_category === undefined ||
       form.features?.plural_category === pluralCategory));
  }

  compositionFor(locale: string): CompositionRules | undefined {
    return this.composition.get(locale);
  }

  chain(locale: string): string[] {
    return [locale, ...(this.localeChain[locale] ?? [])];
  }
}

export class Formatter {
  constructor(private readonly corpus: Corpus) {}

  displayName(identity: Identity, locale: string, width: "long" | "short" | "narrow" = "long"): string {
    for (const candidate of this.corpus.chain(locale)) {
      const form = this.corpus.form(identity, candidate, width);
      if (form?.display_name) return form.display_name;
    }
    throw new MissingForm(identityKey(identity), locale, width);
  }

  format(identity: Identity, number: string, pluralCategory: string, locale: string,
         width: "long" | "short" | "narrow" = "long"): string {
    for (const candidate of this.corpus.chain(locale)) {
      const form = this.corpus.form(identity, candidate, width, pluralCategory);
      if (form?.value) return form.value.replace("{0}", number);
    }
    throw new MissingForm(identityKey(identity), locale, width);
  }

  formatExpression(expression: Expression, number: string | null, locale: string,
                   width: "long" | "short" | "narrow" = "long"): string {
    const rule = this.corpus.compositionFor(locale);
    if (!rule) throw new MissingForm("expression", locale, width);
    const separator = rule.product.separator ?? "";
    const numerator = expression.numerator.map((i) => this.displayName(i, locale, width)).join(separator);
    const denominator = expression.denominator.map((i) => this.displayName(i, locale, width)).join(separator);
    const text = rule.quotient.order === "numerator_first"
      ? rule.quotient.pattern.replace("{0}", numerator).replace("{1}", denominator)
      : rule.quotient.pattern.replace("{1}", denominator).replace("{0}", numerator);
    return number === null ? text : `${number}${separator}${text}`;
  }
}
