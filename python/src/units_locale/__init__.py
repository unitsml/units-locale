"""The units localization model: identities, localized forms, composition, fallback."""

from __future__ import annotations

import json
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any


class MissingForm(Exception):
    """Raised when no form exists after the locale chain is exhausted."""


@dataclass(frozen=True)
class Identity:
    unit: str
    prefix: str | None = None
    power: int | str = 1

    @property
    def key(self) -> str:
        parts = []
        if self.prefix:
            parts.append(f"{self.prefix}*")
        parts.append(self.unit)
        if self.power != 1:
            parts.append(f"^{self.power}")
        return "".join(parts)


@dataclass
class Expression:
    numerator: list[Identity]
    denominator: list[Identity] = field(default_factory=list)


@dataclass
class Form:
    identity: Identity
    locale: str
    width: str
    features: dict[str, Any]
    value: str | None
    display_name: str | None
    status: str
    source: dict[str, Any]


@dataclass
class Composition:
    locale: str
    product_separator: str | None
    quotient_pattern: str
    quotient_order: str
    power: dict[str, str]


class Corpus:
    def __init__(self, data: dict[str, Any]):
        self.schema_version = data["schema_version"]
        self.corpus_version = data["corpus_version"]
        self.forms = [
            Form(
                identity=Identity(
                    unit=form["identity"]["unit"],
                    prefix=form["identity"].get("prefix"),
                    power=form["identity"].get("power", 1),
                ),
                locale=form["locale"],
                width=form["width"],
                features=form.get("features") or {},
                value=form.get("value"),
                display_name=form.get("display_name"),
                status=form["status"],
                source=form["source"],
            )
            for form in data["forms"]
        ]
        self.composition = {
            rule["locale"]: Composition(
                locale=rule["locale"],
                product_separator=rule["product"]["separator"],
                quotient_pattern=rule["quotient"]["pattern"],
                quotient_order=rule["quotient"]["order"],
                power=rule.get("power") or {},
            )
            for rule in data["composition"]
        }
        self.locale_chain = data["locale_chain"]

    @classmethod
    def load(cls, path: str | Path) -> "Corpus":
        return cls(json.loads(Path(path).read_text(encoding="utf-8")))

    def form(self, identity: Identity, locale: str, width: str, plural_category: str | None = None):
        return next(
            (
                form
                for form in self.forms
                if form.identity == identity
                and form.locale == locale
                and form.width == width
                and (
                    plural_category is None
                    or form.features.get("plural_category") is None
                    or form.features.get("plural_category") == plural_category
                )
            ),
            None,
        )

    def chain(self, locale: str) -> list[str]:
        return [locale, *self.locale_chain.get(locale, [])]


class Formatter:
    def __init__(self, corpus: Corpus):
        self.corpus = corpus

    def display_name(self, identity: Identity, locale: str, width: str = "long") -> str:
        for candidate in self.corpus.chain(locale):
            form = self.corpus.form(identity, candidate, width)
            if form and form.display_name:
                return form.display_name
        raise MissingForm(f"no localized form for {identity.key} in {locale} ({width})")

    def format(self, identity: Identity, number: str, plural_category: str, locale: str,
               width: str = "long") -> str:
        for candidate in self.corpus.chain(locale):
            form = self.corpus.form(identity, candidate, width, plural_category)
            if form and form.value:
                return form.value.replace("{0}", number)
        raise MissingForm(f"no localized form for {identity.key} in {locale} ({width})")

    def format_expression(self, expression: Expression, number: str | None, locale: str,
                          width: str = "long") -> str:
        rule = self.corpus.composition.get(locale)
        if rule is None:
            raise MissingForm(f"no composition rules for {locale}")
        separator = rule.product_separator or ""
        numerator = separator.join(self.display_name(i, locale, width) for i in expression.numerator)
        denominator = separator.join(self.display_name(i, locale, width) for i in expression.denominator)
        if rule.quotient_order == "numerator_first":
            text = rule.quotient_pattern.replace("{0}", numerator).replace("{1}", denominator)
        else:
            text = rule.quotient_pattern.replace("{1}", denominator).replace("{0}", numerator)
        return text if number is None else f"{number}{separator}{text}"
