"""The units localization model: identities, localized forms, composition, fallback."""

from __future__ import annotations

import json
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Callable, Iterable

Features = dict[str, Any]


class MissingForm(Exception):
    """Raised when no form exists after the locale chain and symbol fallback."""


def _normalize_power(power: int | str | None) -> int | str:
    if power is None:
        return 1
    text = str(power)
    return int(text) if text.isdigit() else text


@dataclass(frozen=True)
class Identity:
    unit: str
    prefix: str | None = None
    power: int | str = 1

    def __post_init__(self) -> None:
        object.__setattr__(self, "power", _normalize_power(self.power))

    @classmethod
    def from_dict(cls, data: dict[str, Any]) -> "Identity":
        return cls(unit=data["unit"], prefix=data.get("prefix"), power=data.get("power", 1))

    @property
    def key(self) -> str:
        parts: list[str] = []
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

    @classmethod
    def from_dict(cls, data: dict[str, Any]) -> "Expression":
        return cls(
            numerator=[Identity.from_dict(term) for term in data.get("numerator", [])],
            denominator=[Identity.from_dict(term) for term in data.get("denominator", [])],
        )


@dataclass
class Form:
    identity: Identity
    locale: str
    width: str
    features: Features
    value: str | None
    display_name: str | None
    status: str
    source: dict[str, Any]


@dataclass
class QuantityForm:
    quantity: str
    locale: str
    width: str
    features: Features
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
    number_unit_space: str


def _features_match(form_features: Features, requested: Features) -> bool:
    # A requested feature must be carried by the form with the same value.
    return all(
        value is None or (key in form_features and str(form_features[key]) == str(value))
        for key, value in requested.items()
    )


def _field_present(form: Form, wanted: str | None) -> bool:
    if wanted == "value":
        return form.value is not None
    if wanted == "display_name":
        return form.display_name is not None
    return True


class Corpus:
    def __init__(self, data: dict[str, Any]):
        self.schema_version = data["schema_version"]
        self.corpus_version = data["corpus_version"]
        self.forms = [
            Form(
                identity=Identity.from_dict(form["identity"]),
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
        self.quantity_forms = [
            QuantityForm(
                quantity=form["quantity"],
                locale=form["locale"],
                width=form["width"],
                features=form.get("features") or {},
                value=form.get("value"),
                display_name=form.get("display_name"),
                status=form["status"],
                source=form["source"],
            )
            for form in data["quantity_forms"]
        ]
        self.composition = {
            rule["locale"]: Composition(
                locale=rule["locale"],
                product_separator=rule["product"]["separator"],
                quotient_pattern=rule["quotient"]["pattern"],
                quotient_order=rule["quotient"]["order"],
                power=rule.get("power") or {},
                number_unit_space=rule.get("number_unit_space", ""),
            )
            for rule in data["composition"]
        }
        self.locale_chain = data["locale_chain"]
        self.vectors = data.get("vectors", {})

    @classmethod
    def load(cls, path: str | Path) -> "Corpus":
        return cls(json.loads(Path(path).read_text(encoding="utf-8")))

    def form(self, identity: Identity, locale: str, width: str, features: Features | None = None,
             field: str | None = None) -> Form | None:
        requested = features or {}
        return next(
            (
                form
                for form in self.forms
                if form.identity == identity
                and form.locale == locale
                and form.width == width
                and _features_match(form.features, requested)
                and _field_present(form, field)
            ),
            None,
        )

    def quantity_form(self, quantity: str, locale: str, width: str) -> QuantityForm | None:
        return next(
            (
                form
                for form in self.quantity_forms
                if form.quantity == quantity and form.locale == locale and form.width == width
            ),
            None,
        )

    def composition_for(self, locale: str) -> Composition | None:
        return self.composition.get(locale)

    def chain(self, locale: str) -> list[str]:
        return [locale, *self.locale_chain.get(locale, [])]


class Provider:
    """The locale-data provider contract: a provider supplies data only;
    selection and composition belong to the Formatter."""

    def __init__(self, corpus: Corpus, plural_category: Callable[..., str] | None = None):
        self.corpus = corpus
        self._plural_category = plural_category

    def plural_category(self, number: Any, locale: str, kind: str = "cardinal") -> str:
        if self._plural_category is None:
            raise NotImplementedError("no plural-category source configured")
        return self._plural_category(number, locale, kind)

    def locale_chain(self, locale: str) -> list[str]:
        return self.corpus.chain(locale)

    def localized_unit_forms(self, identity: Identity, locale: str,
                             width: str = "long") -> list[Form]:
        return [
            form for form in self.corpus.forms
            if form.identity == identity and form.locale == locale and form.width == width
        ]

    def localized_quantity_forms(self, quantity: str, locale: str) -> list[QuantityForm]:
        return [
            form for form in self.corpus.quantity_forms
            if form.quantity == quantity and form.locale == locale
        ]


class Formatter:
    def __init__(self, corpus: Corpus):
        self.corpus = corpus

    def display_name(self, identity: Identity, locale: str, width: str = "long",
                     features: Features | None = None, symbol: str | None = None) -> str:
        requested_sets: Iterable[Features] = [features or {}]
        if features:
            requested_sets = [features, {}]
        for requested in requested_sets:
            for candidate in self.corpus.chain(locale):
                form = self.corpus.form(identity, candidate, width, requested, "display_name")
                if form and form.display_name:
                    return form.display_name

        if identity.power != 1:
            base = Identity(unit=identity.unit, prefix=identity.prefix)
            try:
                base_name = self.display_name(base, locale, width, features)
            except MissingForm:
                base_name = None
            if base_name is not None:
                return self._power_name(base_name, identity.power, locale)

        if symbol:
            return symbol
        raise MissingForm(f"no localized form for {identity.key} in {locale} ({width})")

    def format(self, identity: Identity, number: str, plural_category: str, locale: str,
               width: str = "long", features: Features | None = None,
               symbol: str | None = None) -> str:
        requested = {**(features or {}), "plural_category": plural_category}
        for candidate in self.corpus.chain(locale):
            form = self.corpus.form(identity, candidate, width, requested, "value")
            if form and form.value:
                return self._substitute(form.value, number, locale)

        if symbol:
            return f"{number}{self._number_space(locale)}{symbol}"
        raise MissingForm(f"no localized form for {identity.key} in {locale} ({width})")

    def quantity_name(self, quantity: str, locale: str, width: str = "long") -> str:
        for candidate in self.corpus.chain(locale):
            form = self.corpus.quantity_form(quantity, candidate, width)
            if form:
                return form.display_name or form.value or ""
        raise MissingForm(f"no localized form for {quantity} in {locale} ({width})")

    def format_expression(self, expression: Expression, number: str | None, locale: str,
                          width: str = "long", symbols: dict[str, str] | None = None) -> str:
        symbols = symbols or {}
        rule = self._composition_rule(locale)
        if rule is None:
            raise MissingForm(f"no localized form for {expression} in {locale} ({width})")

        separator = rule.product_separator or ""
        numerator = separator.join(
            self.display_name(term, locale, width, None, symbols.get(term.key))
            for term in expression.numerator
        )
        denominator = separator.join(
            self.display_name(term, locale, width, {"plural_category": "one"},
                              symbols.get(term.key))
            for term in expression.denominator
        )
        if rule.quotient_order == "numerator_first":
            text = rule.quotient_pattern.replace("{0}", numerator).replace("{1}", denominator)
        else:
            text = rule.quotient_pattern.replace("{1}", denominator).replace("{0}", numerator)
        return text if number is None else f"{number}{rule.number_unit_space}{text}"

    def _substitute(self, value: str, number: str, locale: str) -> str:
        if "{0}" in value:
            return value.replace("{0}", number)
        return f"{number}{self._number_space(locale)}{value}"

    def _power_name(self, base: str, power: int | str, locale: str) -> str:
        rule = self._composition_rule(locale)
        key = str(power)
        pattern = (rule.power.get(key) if rule else None) or \
                  (rule.power.get("n") if rule else None) or "{0}^{1}"
        return pattern.replace("{0}", base).replace("{1}", key)

    def _number_space(self, locale: str) -> str:
        rule = self._composition_rule(locale)
        return rule.number_unit_space if rule and rule.number_unit_space else " "

    def _composition_rule(self, locale: str) -> Composition | None:
        for candidate in self.corpus.chain(locale):
            rule = self.corpus.composition_for(candidate)
            if rule:
                return rule
        return None
