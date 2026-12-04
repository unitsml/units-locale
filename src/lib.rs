//! The units localization model: identities, localized forms,
//! composition and fallback over the frozen conformance corpus.

use std::collections::HashMap;

use serde_json::Value;

const CORPUS: &str = include_str!("../conformance/index.json");

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Identity {
    pub unit: String,
    pub prefix: Option<String>,
    pub power: String,
}

impl Identity {
    pub fn new(unit: &str) -> Self {
        Self {
            unit: unit.to_string(),
            prefix: None,
            power: "1".to_string(),
        }
    }

    pub fn with_prefix(mut self, prefix: &str) -> Self {
        self.prefix = Some(prefix.to_string());
        self
    }

    pub fn with_power(mut self, power: &str) -> Self {
        self.power = power.to_string();
        self
    }

    pub fn from_value(value: &Value) -> Self {
        let power = value
            .get("power")
            .and_then(|p| {
                p.as_u64()
                    .map(|n| n.to_string())
                    .or_else(|| p.as_str().map(str::to_string))
            })
            .unwrap_or_else(|| "1".to_string());
        Self {
            unit: value["unit"].as_str().unwrap_or_default().to_string(),
            prefix: value["prefix"].as_str().map(str::to_string),
            power,
        }
    }

    pub fn key(&self) -> String {
        let mut key = String::new();
        if let Some(prefix) = &self.prefix {
            key.push_str(prefix);
            key.push('*');
        }
        key.push_str(&self.unit);
        if self.power != "1" {
            key.push('^');
            key.push_str(&self.power);
        }
        key
    }
}

#[derive(Clone, Debug)]
pub struct Expression {
    pub numerator: Vec<Identity>,
    pub denominator: Vec<Identity>,
}

impl Expression {
    pub fn from_value(value: &Value) -> Self {
        Self {
            numerator: value["numerator"]
                .as_array()
                .map(|terms| terms.iter().map(Identity::from_value).collect())
                .unwrap_or_default(),
            denominator: value["denominator"]
                .as_array()
                .map(|terms| terms.iter().map(Identity::from_value).collect())
                .unwrap_or_default(),
        }
    }
}

#[derive(Clone, Debug)]
pub struct MissingForm(pub String);

impl std::fmt::Display for MissingForm {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        write!(f, "{}", self.0)
    }
}

impl std::error::Error for MissingForm {}

/// The field a lookup needs: a number pattern or a bare display label.
#[derive(Clone, Copy, PartialEq, Eq)]
pub enum Field {
    Value,
    DisplayName,
}

pub struct Corpus {
    data: Value,
}

impl Corpus {
    pub fn bundled() -> Self {
        Self {
            data: serde_json::from_str(CORPUS).expect("bundled corpus"),
        }
    }

    pub fn from_str(text: &str) -> Self {
        Self {
            data: serde_json::from_str(text).expect("corpus"),
        }
    }

    fn forms(&self) -> &[Value] {
        self.data["forms"].as_array().expect("forms")
    }

    fn quantity_forms(&self) -> &[Value] {
        self.data["quantity_forms"]
            .as_array()
            .expect("quantity forms")
    }

    pub fn vectors(&self, kind: &str) -> &[Value] {
        self.data["vectors"][kind].as_array().expect("vectors")
    }

    fn composition(&self, locale: &str) -> Option<&Value> {
        self.data["composition"]
            .as_array()?
            .iter()
            .find(|rule| rule["locale"].as_str() == Some(locale))
    }

    pub fn chain(&self, locale: &str) -> Vec<String> {
        let mut chain = vec![locale.to_string()];
        if let Some(parents) = self.data["locale_chain"]
            .get(locale)
            .and_then(Value::as_array)
        {
            chain.extend(parents.iter().filter_map(Value::as_str).map(str::to_string));
        }
        chain
    }

    // A requested feature must be carried by the form with the same value;
    // `field` selects a form that carries the field the caller needs.
    pub fn form(
        &self,
        identity: &Identity,
        locale: &str,
        width: &str,
        features: &[(&str, &str)],
        field: Field,
    ) -> Option<&Value> {
        self.forms().iter().find(|form| {
            Identity::from_value(&form["identity"]) == *identity
                && form["locale"].as_str() == Some(locale)
                && form["width"].as_str() == Some(width)
                && features.iter().all(|(key, value)| {
                    form["features"][*key]
                        .as_str()
                        .map_or(false, |found| found == *value)
                })
                && match field {
                    Field::Value => form["value"].as_str().is_some(),
                    Field::DisplayName => form["display_name"].as_str().is_some(),
                }
        })
    }

    pub fn quantity_form(&self, quantity: &str, locale: &str, width: &str) -> Option<&Value> {
        self.quantity_forms().iter().find(|form| {
            form["quantity"].as_str() == Some(quantity)
                && form["locale"].as_str() == Some(locale)
                && form["width"].as_str() == Some(width)
        })
    }
}

/// The host's plural-category engine.
pub trait PluralSource {
    fn plural_category(&self, number: &str, locale: &str, kind: &str) -> String;
}

/// The locale-data provider contract: a provider supplies data only;
/// selection and composition belong to the Formatter.
pub struct Provider<'a> {
    corpus: &'a Corpus,
    plural: Option<&'a dyn PluralSource>,
}

impl<'a> Provider<'a> {
    pub fn new(corpus: &'a Corpus, plural: Option<&'a dyn PluralSource>) -> Self {
        Self { corpus, plural }
    }

    pub fn plural_category(
        &self,
        number: &str,
        locale: &str,
        kind: &str,
    ) -> Result<String, MissingForm> {
        match self.plural {
            Some(source) => Ok(source.plural_category(number, locale, kind)),
            None => Err(MissingForm(
                "no plural-category source configured".to_string(),
            )),
        }
    }

    pub fn locale_chain(&self, locale: &str) -> Vec<String> {
        self.corpus.chain(locale)
    }

    pub fn localized_unit_forms(
        &self,
        identity: &Identity,
        locale: &str,
        width: &str,
    ) -> Vec<&Value> {
        self.corpus
            .forms()
            .iter()
            .filter(|form| {
                Identity::from_value(&form["identity"]) == *identity
                    && form["locale"].as_str() == Some(locale)
                    && form["width"].as_str() == Some(width)
            })
            .collect()
    }

    pub fn localized_quantity_forms(&self, quantity: &str, locale: &str) -> Vec<&Value> {
        self.corpus
            .quantity_forms()
            .iter()
            .filter(|form| {
                form["quantity"].as_str() == Some(quantity)
                    && form["locale"].as_str() == Some(locale)
            })
            .collect()
    }
}

pub struct Formatter {
    corpus: Corpus,
}

impl Formatter {
    pub fn new(corpus: Corpus) -> Self {
        Self { corpus }
    }

    pub fn display_name(
        &self,
        identity: &Identity,
        locale: &str,
        width: &str,
        features: &[(&str, &str)],
        symbol: Option<&str>,
    ) -> Result<String, MissingForm> {
        let requested: &[&[(&str, &str)]] = if features.is_empty() {
            &[&[]]
        } else {
            &[features, &[]]
        };
        for features in requested {
            for candidate in self.corpus.chain(locale) {
                if let Some(form) =
                    self.corpus
                        .form(identity, &candidate, width, features, Field::DisplayName)
                {
                    if let Some(name) = form["display_name"].as_str() {
                        return Ok(name.to_string());
                    }
                }
            }
        }

        if identity.power != "1" {
            let base = Identity {
                unit: identity.unit.clone(),
                prefix: identity.prefix.clone(),
                power: "1".to_string(),
            };
            if let Ok(base_name) = self.display_name(&base, locale, width, features, None) {
                return Ok(self.power_name(&base_name, &identity.power, locale));
            }
        }

        if let Some(symbol) = symbol {
            return Ok(symbol.to_string());
        }
        Err(MissingForm(format!(
            "no localized form for {} in {locale} ({width})",
            identity.key()
        )))
    }

    pub fn format(
        &self,
        identity: &Identity,
        number: &str,
        plural_category: &str,
        locale: &str,
        width: &str,
        features: &[(&str, &str)],
        symbol: Option<&str>,
    ) -> Result<String, MissingForm> {
        let mut requested: Vec<(&str, &str)> = vec![("plural_category", plural_category)];
        requested.extend_from_slice(features);
        for candidate in self.corpus.chain(locale) {
            if let Some(form) =
                self.corpus
                    .form(identity, &candidate, width, &requested, Field::Value)
            {
                if let Some(value) = form["value"].as_str() {
                    return Ok(self.substitute(value, number, locale));
                }
            }
        }

        if let Some(symbol) = symbol {
            return Ok(format!("{}{}{}", number, self.number_space(locale), symbol));
        }
        Err(MissingForm(format!(
            "no localized form for {} in {locale} ({width})",
            identity.key()
        )))
    }

    pub fn quantity_name(
        &self,
        quantity: &str,
        locale: &str,
        width: &str,
    ) -> Result<String, MissingForm> {
        for candidate in self.corpus.chain(locale) {
            if let Some(form) = self.corpus.quantity_form(quantity, &candidate, width) {
                if let Some(name) = form["display_name"].as_str() {
                    return Ok(name.to_string());
                }
                if let Some(value) = form["value"].as_str() {
                    return Ok(value.to_string());
                }
            }
        }
        Err(MissingForm(format!(
            "no localized form for {quantity} in {locale} ({width})"
        )))
    }

    pub fn format_expression(
        &self,
        expression: &Expression,
        number: Option<&str>,
        locale: &str,
        width: &str,
        symbols: &HashMap<String, String>,
    ) -> Result<String, MissingForm> {
        let rule = self.composition_rule(locale).ok_or_else(|| {
            MissingForm(format!(
                "no localized form for expression in {locale} ({width})"
            ))
        })?;
        let separator = rule["product"]["separator"].as_str().unwrap_or_default();

        let numerator = expression
            .numerator
            .iter()
            .map(|identity| {
                self.display_name(
                    identity,
                    locale,
                    width,
                    &[],
                    symbols.get(&identity.key()).map(String::as_str),
                )
            })
            .collect::<Result<Vec<_>, _>>()?
            .join(separator);

        let denominator = expression
            .denominator
            .iter()
            .map(|identity| {
                self.display_name(
                    identity,
                    locale,
                    width,
                    &[("plural_category", "one")],
                    symbols.get(&identity.key()).map(String::as_str),
                )
            })
            .collect::<Result<Vec<_>, _>>()?
            .join(separator);

        let pattern = rule["quotient"]["pattern"].as_str().unwrap_or_default();
        let text = if rule["quotient"]["order"].as_str() == Some("numerator_first") {
            pattern
                .replace("{0}", &numerator)
                .replace("{1}", &denominator)
        } else {
            pattern
                .replace("{1}", &denominator)
                .replace("{0}", &numerator)
        };

        match number {
            Some(number) => Ok(format!(
                "{number}{}{text}",
                rule["number_unit_space"].as_str().unwrap_or(" ")
            )),
            None => Ok(text),
        }
    }

    fn substitute(&self, value: &str, number: &str, locale: &str) -> String {
        if value.contains("{0}") {
            value.replace("{0}", number)
        } else {
            format!("{}{}{}", number, self.number_space(locale), value)
        }
    }

    fn power_name(&self, base: &str, power: &str, locale: &str) -> String {
        let pattern = self
            .composition_rule(locale)
            .and_then(|rule| rule.get("power"))
            .and_then(|power_rules| {
                power_rules
                    .get(power)
                    .or_else(|| power_rules.get("n"))
                    .and_then(Value::as_str)
            })
            .unwrap_or("{0}^{1}");
        pattern.replace("{0}", base).replace("{1}", power)
    }

    fn number_space(&self, locale: &str) -> String {
        self.composition_rule(locale)
            .and_then(|rule| rule["number_unit_space"].as_str())
            .unwrap_or(" ")
            .to_string()
    }

    fn composition_rule(&self, locale: &str) -> Option<&Value> {
        self.corpus
            .chain(locale)
            .into_iter()
            .find_map(|candidate| self.corpus.composition(&candidate))
    }
}
