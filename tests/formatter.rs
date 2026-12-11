use std::collections::HashMap;

use serde_json::Value;

use unitsdb_locale::{Corpus, Expression, Formatter, Identity, PluralSource, Provider};

fn formatter() -> Formatter {
    Formatter::new(Corpus::bundled())
}

fn string(vector: &Value, key: &str) -> String {
    vector[key].as_str().expect(key).to_string()
}

#[test]
fn replays_every_format_vector() {
    let f = formatter();
    let corpus = Corpus::bundled();
    for vector in corpus.vectors("format") {
        let identity = Identity::from_value(&vector["identity"]);
        let actual = f
            .format(
                &identity,
                &string(vector, "number"),
                &string(vector, "plural_category"),
                &string(vector, "locale"),
                &string(vector, "width"),
                &[],
                None,
            )
            .expect(vector.to_string().as_str());
        assert_eq!(actual, string(vector, "expected"), "{vector}");
    }
}

#[test]
fn replays_every_display_name_vector() {
    let f = formatter();
    let corpus = Corpus::bundled();
    for vector in corpus.vectors("display_name") {
        let identity = Identity::from_value(&vector["identity"]);
        let symbol = vector.get("symbol").and_then(Value::as_str);
        let features: Vec<(&str, &str)> = vector
            .get("features")
            .and_then(Value::as_object)
            .map(|object| {
                object
                    .iter()
                    .filter_map(|(key, value)| value.as_str().map(|value| (key.as_str(), value)))
                    .collect()
            })
            .unwrap_or_default();
        let actual = f
            .display_name(
                &identity,
                &string(vector, "locale"),
                &string(vector, "width"),
                &features,
                symbol,
            )
            .expect(vector.to_string().as_str());
        assert_eq!(actual, string(vector, "expected"), "{vector}");
    }
}

#[test]
fn replays_every_quantity_name_vector() {
    let f = formatter();
    let corpus = Corpus::bundled();
    for vector in corpus.vectors("quantity_name") {
        let actual = f
            .quantity_name(
                &string(vector, "quantity"),
                &string(vector, "locale"),
                vector
                    .get("width")
                    .and_then(Value::as_str)
                    .unwrap_or("long"),
            )
            .expect(vector.to_string().as_str());
        assert_eq!(actual, string(vector, "expected"), "{vector}");
    }
}

#[test]
fn replays_every_composition_vector() {
    let f = formatter();
    let corpus = Corpus::bundled();
    for vector in corpus.vectors("composition") {
        let expression = Expression::from_value(&vector["expression"]);
        let actual = f
            .format_expression(
                &expression,
                vector.get("number").and_then(Value::as_str),
                &string(vector, "locale"),
                &string(vector, "width"),
                &HashMap::new(),
            )
            .expect(vector.to_string().as_str());
        assert_eq!(actual, string(vector, "expected"), "{vector}");
    }
}

#[test]
fn replays_every_fallback_vector() {
    let f = formatter();
    let corpus = Corpus::bundled();
    for vector in corpus.vectors("fallback") {
        let identity = Identity::from_value(&vector["identity"]);
        let actual = f
            .format(
                &identity,
                vector.get("number").and_then(Value::as_str).unwrap_or(""),
                vector
                    .get("plural_category")
                    .and_then(Value::as_str)
                    .unwrap_or("other"),
                &string(vector, "locale"),
                &string(vector, "width"),
                &[],
                vector.get("symbol").and_then(Value::as_str),
            )
            .expect(vector.to_string().as_str());
        assert_eq!(actual, string(vector, "expected"), "{vector}");
    }
}

#[test]
fn provider_supplies_data_only() {
    struct Source;

    impl PluralSource for Source {
        fn plural_category(&self, number: &str, locale: &str, _kind: &str) -> String {
            format!("{locale}:{number}")
        }
    }

    let corpus = Corpus::bundled();
    let source = Source;
    let provider = Provider::new(&corpus, Some(&source));

    assert_eq!(provider.locale_chain("fr-CA"), vec!["fr-CA", "fr"]);

    let kilometer = Identity::new("u:meter").with_prefix("p:kilo");
    let forms = provider.localized_unit_forms(&kilometer, "fr", "long");
    assert!(forms
        .iter()
        .any(|form| form["value"].as_str() == Some("{0}\u{00a0}kilomètre")));

    assert_eq!(provider.localized_quantity_forms("q:length", "fr").len(), 1);
    assert!(provider
        .localized_quantity_forms("q:luminosity", "en")
        .is_empty());
    assert_eq!(
        provider
            .plural_category("2", "fr", "cardinal")
            .expect("plural source"),
        "fr:2"
    );
    assert!(Provider::new(&corpus, None)
        .plural_category("2", "fr", "cardinal")
        .is_err());
}

#[test]
fn raises_missing_form_for_every_missing_vector() {
    let f = formatter();
    let corpus = Corpus::bundled();
    for vector in corpus.vectors("missing") {
        let result = match string(vector, "operation").as_str() {
            "display_name" => f.display_name(
                &Identity::from_value(&vector["identity"]),
                &string(vector, "locale"),
                vector
                    .get("width")
                    .and_then(Value::as_str)
                    .unwrap_or("long"),
                &[],
                None,
            ),
            "format" => f.format(
                &Identity::from_value(&vector["identity"]),
                vector.get("number").and_then(Value::as_str).unwrap_or(""),
                vector
                    .get("plural_category")
                    .and_then(Value::as_str)
                    .unwrap_or("other"),
                &string(vector, "locale"),
                vector
                    .get("width")
                    .and_then(Value::as_str)
                    .unwrap_or("long"),
                &[],
                None,
            ),
            "quantity_name" => f.quantity_name(
                &string(vector, "quantity"),
                &string(vector, "locale"),
                vector
                    .get("width")
                    .and_then(Value::as_str)
                    .unwrap_or("long"),
            ),
            other => panic!("unknown operation {other}"),
        };
        assert!(result.is_err(), "{vector}");
    }
}
