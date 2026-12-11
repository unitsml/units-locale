from pathlib import Path

import pytest

from unitsdb_locale import Corpus, Expression, Formatter, Identity, MissingForm, Provider

CORPUS = Path(__file__).resolve().parents[2] / "conformance" / "index.json"


@pytest.fixture(scope="module")
def corpus():
    return Corpus.load(CORPUS)


@pytest.fixture(scope="module")
def formatter(corpus):
    return Formatter(corpus)


def test_format_vectors(formatter, corpus):
    for vector in corpus.vectors["format"]:
        actual = formatter.format(
            Identity.from_dict(vector["identity"]),
            vector["number"],
            vector["plural_category"],
            vector["locale"],
            vector["width"],
        )
        assert actual == vector["expected"], vector


def test_display_name_vectors(formatter, corpus):
    for vector in corpus.vectors["display_name"]:
        actual = formatter.display_name(
            Identity.from_dict(vector["identity"]),
            vector["locale"],
            vector["width"],
            vector.get("features"),
            vector.get("symbol"),
        )
        assert actual == vector["expected"], vector


def test_quantity_name_vectors(formatter, corpus):
    for vector in corpus.vectors["quantity_name"]:
        actual = formatter.quantity_name(
            vector["quantity"], vector["locale"], vector.get("width", "long")
        )
        assert actual == vector["expected"], vector


def test_composition_vectors(formatter, corpus):
    for vector in corpus.vectors["composition"]:
        actual = formatter.format_expression(
            Expression.from_dict(vector["expression"]),
            vector.get("number"),
            vector["locale"],
            vector["width"],
        )
        assert actual == vector["expected"], vector


def test_fallback_vectors(formatter, corpus):
    for vector in corpus.vectors["fallback"]:
        actual = formatter.format(
            Identity.from_dict(vector["identity"]),
            vector.get("number", ""),
            vector.get("plural_category", "other"),
            vector["locale"],
            vector["width"],
            None,
            vector.get("symbol"),
        )
        assert actual == vector["expected"], vector


def test_missing_vectors(formatter, corpus):
    for vector in corpus.vectors["missing"]:
        with pytest.raises(MissingForm):
            operation = vector["operation"]
            if operation == "display_name":
                formatter.display_name(
                    Identity.from_dict(vector["identity"]), vector["locale"],
                    vector.get("width", "long"))
            elif operation == "format":
                formatter.format(
                    Identity.from_dict(vector["identity"]), vector.get("number", ""),
                    vector.get("plural_category", "other"), vector["locale"],
                    vector.get("width", "long"))
            elif operation == "quantity_name":
                formatter.quantity_name(
                    vector["quantity"], vector["locale"], vector.get("width", "long"))


def test_missing_subject_in_message(formatter):
    with pytest.raises(MissingForm, match="no localized form for u:parsec"):
        formatter.display_name(Identity(unit="u:parsec"), "en")


def test_provider_supplies_data_only(corpus):
    provider = Provider(corpus, lambda number, locale, kind="cardinal": f"{locale}:{number}")
    kilometer = Identity(unit="u:meter", prefix="p:kilo")

    assert provider.locale_chain("fr-CA") == ["fr-CA", "fr"]
    assert any(form.value == "{0} kilomètre"
               for form in provider.localized_unit_forms(kilometer, "fr"))
    assert [form.display_name for form in provider.localized_quantity_forms("q:length", "fr")] == [
        "longueur"
    ]
    assert provider.localized_quantity_forms("q:luminosity", "en") == []
    assert provider.plural_category(2, "fr") == "fr:2"
    with pytest.raises(NotImplementedError, match="no plural-category source"):
        Provider(corpus).plural_category(2, "fr")
