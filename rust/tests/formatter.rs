use units_locale::{Corpus, Expression, Formatter, Identity};

fn formatter() -> Formatter {
    Formatter::new(Corpus::bundled())
}

fn kilometer() -> Identity {
    Identity::new("u:meter").with_prefix("p:kilo")
}

#[test]
fn selects_the_pluralized_pattern() {
    let f = formatter();
    assert_eq!(
        f.format(&kilometer(), "2", "other", "fr", "long").unwrap(),
        "2 kilomètres"
    );
    assert_eq!(
        f.format(&kilometer(), "21", "one", "ru", "long").unwrap(),
        "21 километр"
    );
    assert_eq!(
        f.format(&kilometer(), "5", "many", "ru", "long").unwrap(),
        "5 километров"
    );
}

#[test]
fn returns_the_bare_display_name() {
    assert_eq!(
        formatter()
            .display_name(&kilometer(), "en", "long")
            .unwrap(),
        "kilometers"
    );
}

#[test]
fn falls_back_along_the_locale_chain() {
    assert_eq!(
        formatter()
            .format(&kilometer(), "2", "other", "fr-CA", "long")
            .unwrap(),
        "2 kilomètres"
    );
}

#[test]
fn composes_a_quotient() {
    let expression = Expression {
        numerator: vec![kilometer()],
        denominator: vec![Identity::new("u:hour")],
    };
    let f = formatter();
    assert_eq!(
        f.format_expression(&expression, Some("5"), "en", "long")
            .unwrap(),
        "5 kilometers per hour"
    );
    assert_eq!(
        f.format_expression(&expression, Some("5"), "fr", "long")
            .unwrap(),
        "5 kilomètres par heure"
    );
}

#[test]
fn raises_an_explicit_missing_form() {
    assert!(formatter()
        .display_name(&Identity::new("u:parsec"), "en", "long")
        .is_err());
}
