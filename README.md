# MERIDIAN RWA — контракты и скрипты деплоя

Каркас протокола для Robinhood Chain testnet (chainId **46630**): пул с тремя ERC-4626
траншами, полисы, скоринг, оракул оценки и Stylus-движок расчёта премии.

> **Статус:** тестнет-каркас, не аудирован. Роли — обычные EOA. Перед мейннетом нужны
> мультисиг, таймлок, внешний аудит Solidity и Rust, юридическая обвязка.

## Состав

```
src/
  MockUSDG.sol          тестовый стейблкоин (6 decimals, свободный mint)
  MeridianVault.sol     ERC-4626 транш: cap, lockup, выплата клеймов
  PolicyNFT.sol         полис как ERC-721 с условиями и статусом
  ValuationOracle.sol   оценка актива из двух независимых источников
  Underwriting.sol      продукты, скоринг, цена, выпуск полиса
  Claims.sol            заявка, 2-из-3 подтверждений, таймлок, выплата
  PremiumMath.sol       резервная формула цены (если Stylus недоступен)
  interfaces/IPricingEngine.sol
script/Deploy.s.sol     деплой всего стека одной транзакционной сессией
test/PremiumMath.t.sol  проверка формулы цены
stylus/pricing-engine/  Rust/WASM контракт Stylus: quote()
scripts/                обёртки деплоя для bash и PowerShell
```

## 1. Что нужно установить

```bash
# Foundry
curl -L https://foundry.paradigm.xyz | bash
foundryup

# Rust + Stylus
rustup target add wasm32-unknown-unknown
cargo install cargo-stylus
```

Проверка:

```bash
forge --version
cargo stylus --version
```

## 2. Зависимости Solidity

```bash
forge install OpenZeppelin/openzeppelin-contracts@v5.1.0 --no-commit
forge install foundry-rs/forge-std --no-commit
```

`remappings.txt` уже указывает `@openzeppelin/` на `lib/openzeppelin-contracts/`.

## 3. Переменные окружения

Скопируй `.env.example` в `.env` и заполни:

```bash
RH_RPC=https://<testnet-rpc-из-документации-сети>
RH_CHAIN_ID=46630
PRIVATE_KEY=0x...
```

RPC берётся на странице `docs.robinhood.com/chain/connecting` (документация сети) —
в репозиторий он не зашит, чтобы не устаревать.

## 4. Сборка и тесты

```bash
forge build
forge test -vv
```

## 5. Деплой Solidity

```bash
source .env
forge script script/Deploy.s.sol:Deploy \
  --rpc-url $RH_RPC \
  --private-key $PRIVATE_KEY \
  --broadcast
```

Скрипт разворачивает и связывает:

| Шаг | Контракт | Настройка |
|---|---|---|
| 1 | MockUSDG | — |
| 2 | MeridianVault ×3 | senior/mezz/junior, cap, lockup |
| 3 | PolicyNFT | менеджеры: Underwriting и Claims |
| 4 | ValuationOracle | два аттестера, допуск 10% |
| 5 | Underwriting | 5 продуктов, min premium $25k |
| 6 | Claims | порог 2-из-3, таймлок 7 дней, junior как платёжный пул |

## 6. Деплой Stylus-движка

```bash
cd stylus/pricing-engine
cargo stylus check --endpoint $RH_RPC
cargo stylus deploy --endpoint $RH_RPC --private-key $PRIVATE_KEY
```

`cargo stylus check` заодно покажет, активирован ли Stylus на сети. Если команда
возвращает ошибку активации — движок пока не поддержан, и `Underwriting` продолжит
считать премию через `PremiumMath` (фолбэк уже встроен).

## 7. Подключение движка к андеррайтингу

```bash
cast send <UNDERWRITING_ADDR> "setPricingEngine(address)" <STYLUS_ADDR> \
  --rpc-url $RH_RPC --private-key $PRIVATE_KEY
```

Проверка, что цена считается через Stylus:

```bash
cast call <UNDERWRITING_ADDR> "quote(uint8,uint256,uint8,uint16,uint256)" 1 10000000000 2 1500 12 \
  --rpc-url $RH_RPC
```

Результат должен совпасть с локальным `PremiumMath.quote`.

## 8. Быстрый сценарий после деплоя

```bash
# выдать себе тестовые USDG
cast send <USDG> "mint(address,uint256)" $ADDRESS 1000000000000 --rpc-url $RH_RPC --private-key $PRIVATE_KEY

# одобрить премию
cast send <USDG> "approve(address,uint256)" <UNDERWRITING> 1000000000 --rpc-url $RH_RPC --private-key $PRIVATE_KEY

# купить полис: продукт 1, лимит $10k, tier B, франшиза 15%, 12 мес
cast send <UNDERWRITING> "issue(uint8,uint256,uint8,uint16,uint256,bytes32)" \
  1 10000000000 2 1500 12 0x0000000000000000000000000000000000000000000000000000000000000000 \
  --rpc-url $RH_RPC --private-key $PRIVATE_KEY
```

## 9. Сеть и ограничения

- Robinhood Chain — L2 на Arbitrum Orbit, газ в ETH, chainId 46630 (testnet).
- `block.number` — оценка L1; для времени используем `block.timestamp`.
- Случайности в сети нет (`prevrandao` константа) — в контрактах не используется.
- Адреса из L1 алиасятся — в access-control не полагаемся на `tx.origin`.
- Testnet USDG — мок, к реальному Paxos USDG отношения не имеет.

## 10. Что сделать до мейннета

1. Аудит Solidity и Rust, differential-тесты Stylus против `PremiumMath`.
2. Мультисиг и таймлок на owner-функции, вынос ключей в Fireblocks/BitGo.
3. Ограничение `mint` у MockUSDG или замена на реальный USDG.
4. Публикация резервов и экспозиции (Reserve Oracle).
5. Юридическое заключение по продукту: это не страхование.

## 11. Известные ограничения каркаса

- Lockup считается по адресу, который сделал депозит: перевод долей ERC-4626
  сбрасывает его для получателя. Для тестнета допустимо, для продакшена нужен
  учёт lockup по долям (ERC-20 `_update` + перенос срока).
- `MockUSDG.mint` открыт всем — это тестовые деньги, не USDG от Paxos.
- Роли (owner, officer, attester) — обычные EOA, без мультисига и таймлока.
- `Claims.execute` может вызвать любой адрес после таймлока: выплата уже одобрена,
  это сделано намеренно, чтобы выплату не мог задержать один оператор.
- Stylus-код написан под `stylus-sdk 0.7`. Если у тебя 0.6 — замени `#[public]`
  на `#[external]` и проверь импорты стораджа.
- Проверка формулы без компилятора контрактов: `rustc tools/check_math.rs -o check_math`
  и запустить — сверяет арифметику с примерами из документа.

