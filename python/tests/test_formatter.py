from pathlib import Path

import pytest

from units_locale import Corpus, Expression, Formatter, Identity, MissingForm

CORPUS = Path(__file__).resolve().parents[2] / "conformance" / "index.json"


@pytest.fixture(scope="module")
def formatter():
    return Formatter(Corpus.load(CORPUS))


def test_pluralized_pattern(formatter):
    km = Identity(unit="u:meter", prefix="p:kilo")
    assert formatter.format(km, "2", "other", "fr") == "2 kilomètres"
    assert formatter.format(km, "21", "one", "ru") == "21 километр"
    assert formatter.format(km, "5", "many", "ru") == "5 километров"


def test_display_name(formatter):
    assert formatter.display_name(Identity(unit="u:meter", prefix="p:kilo"), "en") == "kilometers"


def test_locale_chain(formatter):
    km = Identity(unit="u:meter", prefix="p:kilo")
    assert formatter.format(km, "2", "other", "fr-CA") == "2 kilomètres"


def test_composition(formatter):
    expression = Expression(numerator=[Identity(unit="u:meter", prefix="p:kilo")],
                            denominator=[Identity(unit="u:hour")])
    assert formatter.format_expression(expression, "5", "en") == "5 kilometers per hour"
    assert formatter.format_expression(expression, "5", "fr") == "5 kilomètres par heure"


def test_missing_form(formatter):
    with pytest.raises(MissingForm):
        formatter.display_name(Identity(unit="u:parsec"), "en")
