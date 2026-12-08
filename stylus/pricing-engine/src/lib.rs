#![cfg_attr(not(any(test, feature = "export-abi")), no_main)]
extern crate alloc;

use alloy_primitives::U256;
use stylus_sdk::{prelude::*, storage::StorageU256};

#[entrypoint]
#[storage]
pub struct PricingEngine {
    engine_version: StorageU256,
}

#[public]
impl PricingEngine {
    pub fn quote(
        &self,
        limit: U256,
        base_rate_bps: U256,
        score_mult_bps: U256,
        ded_mult_bps: U256,
        term_months: U256,
        min_premium: U256,
    ) -> U256 {
        let bps = U256::from(10_000u64);
        let denominator = bps * bps * bps * U256::from(12u64);
        let numerator = limit * base_rate_bps * score_mult_bps * ded_mult_bps * term_months;
        let premium = numerator / denominator;
        if premium < min_premium { min_premium } else { premium }
    }

    pub fn version(&self) -> U256 {
        self.engine_version.get()
    }

    pub fn set_version(&mut self, version: U256) {
        self.engine_version.set(version);
    }
}
