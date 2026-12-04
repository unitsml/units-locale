//! The units localization model: identities, localized forms,
//! composition and fallback over the frozen conformance corpus.

use serde_json::Value;

const CORPUS: &str = include_str!("../../conformance/index.json");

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

#[derive(Clone, Debug)]
pub struct MissingForm(pub String);

impl std::fmt::Display for MissingForm {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        write!(f, "{}", self.0)
    }
}

impl std::error::Error for MissingForm {}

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

    fn identity_of(form: &Value) -> Identity {
        let id = &form["identity"];
        Identity {
            unit: id["unit"].as_str().unwrap_or_default().to_string(),
            prefix: id["prefix"].as_str().map(str::to_string),
            power: id
                .get("power")
                .and_then(|p| {
                    p.as_u64()
                        .map(|n| n.to_string())
                        .or_else(|| p.as_str().map(str::to_string))
                })
                .unwrap_or_else(|| "1".to_string()),
        }
    }

    pub fn form(
        &self,
        identity: &Identity,
        locale: &str,
        width: &str,
        plural_category: Option<&str>,
    ) -> Option<&Value> {
        self.forms().iter().find(|form| {
            Self::identity_of(form) == *identity
                && form["locale"].as_str() == Some(locale)
                && form["width"].as_str() == Some(width)
                && plural_category.map_or(true, |category| {
                    form["features"]["plural_category"]
                        .as_str()
                        .map_or(true, |c| c == category)
                })
        })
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
    ) -> Result<String, MissingForm> {
        for candidate in self.corpus.chain(locale) {
            if let Some(form) = self.corpus.form(identity, &candidate, width, None) {
                if let Some(name) = form["display_name"].as_str() {
                    return Ok(name.to_string());
                }
            }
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
    ) -> Result<String, MissingForm> {
        for candidate in self.corpus.chain(locale) {
            if let Some(form) = self
                .corpus
                .form(identity, &candidate, width, Some(plural_category))
            {
                if let Some(value) = form["value"].as_str() {
                    return Ok(value.replace("{0}", number));
                }
            }
        }
        Err(MissingForm(format!(
            "no localized form for {} in {locale} ({width})",
            identity.key()
        )))
    }

    pub fn format_expression(
        &self,
        expression: &Expression,
        number: Option<&str>,
        locale: &str,
        width: &str,
    ) -> Result<String, MissingForm> {
        let rule = self
            .corpus
            .composition(locale)
            .ok_or_else(|| MissingForm(format!("no composition rules for {locale}")))?;
        let separator = rule["product"]["separator"].as_str().unwrap_or_default();
        let numerator = expression
            .numerator
            .iter()
            .map(|i| self.display_name(i, locale, width))
            .collect::<Result<Vec<_>, _>>()?
            .join(separator);
        let denominator = expression
            .denominator
            .iter()
            .map(|i| self.display_name(i, locale, width))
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
        Ok(number.map_or(text.clone(), |n| format!("{n}{separator}{text}")))
    }
}
