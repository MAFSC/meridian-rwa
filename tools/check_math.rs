// Standalone check of the premium formula (no external crates).
// Mirrors PremiumMath.quote and the Stylus quote() implementation.

fn quote(limit: u128, base: u128, score: u128, ded: u128, months: u128, min: u128) -> u128 {
    let bps: u128 = 10_000;
    let denom = bps * bps * bps * 12;
    let num = limit * base * score * ded * months;
    let p = num / denom;
    if p < min { min } else { p }
}

fn main() {
    let usd = 1_000_000u128; // 6 decimals

    // $10M, 2%, tier B (1.0), deductible 15% (0.7), 12m -> $140k
    let a = quote(10_000_000 * usd, 200, 10_000, 7_000, 12, 25_000 * usd);
    assert_eq!(a, 140_000 * usd);

    // $10M, 2%, tier A (0.75), deductible 10% (0.8), 12m -> $120k
    let b = quote(10_000_000 * usd, 200, 7_500, 8_000, 12, 25_000 * usd);
    assert_eq!(b, 120_000 * usd);

    // small policy falls back to the $25k minimum
    let c = quote(100_000 * usd, 200, 10_000, 10_000, 1, 25_000 * usd);
    assert_eq!(c, 25_000 * usd);

    // half term is half price
    let half = quote(10_000_000 * usd, 200, 10_000, 7_000, 6, 25_000 * usd);
    assert_eq!(half * 2, a);

    // $50M custody, 2%, tier C (1.3), 20% deductible (0.6) -> $780k
    let d = quote(50_000_000 * usd, 200, 13_000, 6_000, 12, 25_000 * usd);
    assert_eq!(d, 780_000 * usd);

    println!("all premium checks passed");
}
