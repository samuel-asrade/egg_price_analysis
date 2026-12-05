
# Egg price analysis using web scraped data

[![R](https://img.shields.io/badge/R-4.5.2-276DC3?logo=r&logoColor=white)](https://www.r-project.org/)
[![Scrape
data](https://img.shields.io/badge/Kroger%20snapshot-December%203,%202026-F47230)](#workflow-at-a-glance)
[![Data](https://img.shields.io/badge/data-Kroger%20%7C%20Census%20%7C%20USDA%20%7C%20BEA-2E7D32)](#data-sources-and-terms-of-use)
[![License:
MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

This is an R pipeline that collects egg products listed online at
**1,137 Kroger-family stores**, links every store to its neighborhood,
its nearby competitors, its state’s price level and its state’s bird-flu
record, and turns the result into descriptive tables, figures and
regressions. Three scripts do everything: `01.R` collects the data,
`02.R` cleans and links it, and `03.R` analyzes it.

![Map of the cheapest dozen eggs at each Kroger-family store in the
lower 48 states](analysis/figures/fig7.png)

## At a glance

| Item | Details |
|:---|:---|
| Kroger data scrape date | December 3, 2026 |
| Eggs (store × product) | 38,171 |
| Stores | 1,137 in 33 states, under 18 Kroger chains |
| Products | 135 distinct UPCs from 30 brands |
| Neighborhoods | ACS 2024 5-year estimates for each store’s census tract |
| Competitors | SNAP-authorized supermarkets and super stores (USDA) |
| Bird flu and egg supply | State totals, November 2024 to October 2026 (USDA APHIS and NASS) |
| Price levels | BEA regional price parities by state, 2024 |
| Outputs | 4 descriptive tables, 7 figures, 3 regression tables |

## Contents

1.  [Highlights](#highlights)
2.  [Questions](#questions)
3.  [Workflow at a glance](#workflow-at-a-glance)
4.  [Step 1: Data acquisition](#step-1-data-acquisition)
5.  [Step 2: Cleaning and joining](#step-2-cleaning-and-joining)
6.  [Step 3: Analysis](#step-3-analysis)
7.  [Results gallery](#results-gallery)
8.  [Repository structure](#repository-structure)
9.  [How to reproduce](#how-to-reproduce)
10. [Data dictionary](#data-dictionary)
11. [Limitations](#limitations)
12. [Data sources and terms of use](#data-sources-and-terms-of-use)
13. [License](#license)
14. [Disclaimer](#disclaimer)
15. [Contact](#contact)

## Highlights

- **Store brands are the low-price option.** The median conventional
  dozen costs \$1.79 under Kroger’s own labels and \$4.39 under national
  brands.
- **Prices sit on a few price points.** 95% of regular prices end in 9
  (mostly either .99 or .49), and only 24 of the 100 possible cent
  endings appear.
- **The price floor barely moves with income.** The cheapest dozen
  averages \$1.75 in the lowest-income quartile and \$1.85 in the
  highest.
- **Each step up in production method costs more, and the store-brand
  saving shrinks.** The median store-brand dozen rises to \$3.39 for
  cage-free, \$4.29 for free-range, \$4.86 for organic and \$6.49 for
  pasture-raised eggs, while the national-brand median tops out at
  \$7.99. Kroger’s own labels save 59% on conventional eggs but only 19%
  on pasture-raised ones (Table 1, Figure 1).
- **Production method and brand set the price, and egg size hardly
  matters.** Comparing cartons in the same chain and state with all
  other traits held fixed, a dozen costs 35% more if free-range, 48%
  more if organic and 83% more if pasture-raised than a conventional
  dozen; cage-free adds 14%, but that is not statistically significant.
  Brown shells cost 36% more than white ones and store brands 38% less
  than national brands. Per dozen, 30-egg cartons cost 14% less and
  60-egg cartons 20% less than 12-egg cartons. Egg size and kosher or
  non-GMO claims show no clear effect (Regression table 2, Figure 4).
- **The price floor follows geography.** Of the 1,128 stores on the map,
  43% sell their cheapest dozen below the \$1.79 median, 38% at exactly
  \$1.79 and 19% above it (Figure 7).
- **Kroger stores charge differently for premium and least expensive
  eggs depending on how many competing** **stores are within 10 km.**
  For example, the cheapest dozen averages \$2.03 at the 125 stores with
  no Walmart within 10 km, against about \$1.75 where there is at least
  one, and \$1.83 with no Aldi nearby, against \$1.73 to \$1.76 with one
  or more. Premium cartons move the other way. For example, they average
  \$6.80 with no Target nearby and \$7.06 with three or more, and \$6.83
  against \$7.08 for Costco or Sam’s Club, so the gap between cheap and
  premium eggs widens (Figure 3).
- **Richer neighborhoods get more choice and fuller shelves.** Across
  stores, the number of egg products listed rises with tract income (r =
  0.21) and the share of college graduates (0.28) and falls with the
  share of SNAP households (-0.26). The share out of stock moves the
  opposite way (income -0.16, SNAP 0.15), and stores that list more
  products run out less often (-0.23). These correlations are modest.
  Across states, the average egg price follows the price level of goods
  (r = 0.69). (Tables 3 and 4). At stores in the lowest tract-income
  quartile, 15.0% of eggs were out of stock, against 8.7% in the highest
  quartile (Figure 2).
- **For the same product, the neighborhood barely moves the price or the
  search order.** Comparing the same carton across stores of the same
  chain and state, doubling tract income goes with a 0.3% higher price
  and each extra Walmart within 10 km with a 0.3% lower price. Aldi,
  Target, Sam’s, and Costco show no clear link (Regression table 1). In
  the online search list, out-of-stock cartons sit about 15% further
  down, while tract income moves positions by less than 2% (Regression
  table 3).

These are descriptive patterns from a single day. See
[Limitations](#limitations).

## Questions

| Question | Where to look |
|:---|:---|
| How much do production method (conventional, cage-free, free-range, organic, pasture-raised) and brand change the price of a dozen eggs? | Table 1, Figures 1 and 4, Regression table 2 |
| Do stores in lower-income neighborhoods charge different prices, carry different eggs or run out of stock more often? | Tables 2 and 3, Figure 2 |
| Are egg prices lower where Walmart, Aldi, Target or warehouse clubs are nearby? | Figure 3, Regression table 1 |
| Where is the cheapest dozen cheapest? | Figure 7 |
| Do states hit harder by bird flu show higher prices or emptier shelves? | Table 4, Figure 5 |
| How does Kroger set and show egg prices online? | Figure 6 (price endings), Regression table 3 (search position) |

## Workflow at a glance

| Step | Script | Reads | Outputs |
|:---|:---|:---|:---|
| 1\. Acquisition | `script/01.R` | Web APIs and websites | `raw/`, `clean/` |
| 2\. Cleaning and joining | `script/02.R` | `clean/`, `raw/` | `analysis/kroger_analysis.csv` |
| 3\. Analysis | `script/03.R` | `analysis/kroger_analysis.csv`, `raw/shapes/states/` | `analysis/desc_tables/`, `analysis/figures/`, `analysis/reg_tables/` |

## Step 1: Data acquisition

`script/01.R` collects eleven datasets. Each block saves the file as
downloaded in `raw/` and, where the cleaning is light, a tidy copy in
`clean/`.

| \# | Source | What it provides | How it is collected | Saved as |
|---:|:---|:---|:---|:---|
| 1 | U.S. Census Gazetteer, counties (2026) | State name, county name, county FIPS code, and center point of every county | Dynamic scraping using Selenider and Chromote | `raw/census/2026_Gaz_counties_national.txt`, `clean/2026_Gaz_counties_clean.csv` |
| 2 | Kroger store locations | Kroger-family stores near each county center | Web-scraping with API credentials | `raw/kroger/kroger_county_stores_raw.rds` |
| 3 | Kroger Products | Every product returned by a search for “eggs” at each store | Web-scraping with API credentials | `raw/kroger/kroger_eggs_raw.rds`, `clean/clean_kroger_eggs.csv` |
| 4 | U.S. Census Geocoder | Census tract geoid and area of each store (ACS 2024 boundaries) | Dynamic scraping | `raw/census/store_tracts.csv` |
| 5 | American Community Survey 2024 5-year (Census API) | Tract income, population, race, education, age, household size, SNAP use | Web-scraping with API credentials | `raw/census/acs_tract_2024.csv`, `clean/clean_store_tract_acs2024.csv` |
| 6 | USDA FNS SNAP retailer locations (ArcGIS) | Location and name of every SNAP-authorized supermarket and super store | Dynamic scraping | `raw/usda/snap_retailers.csv` |
| 7 | BEA regional price parities (SARPP) | State price levels 2008 to 2024: all items, goods, housing, utilities, other | Direct download with static Scraping | `raw/bea/`, `clean/clean_rpp_state.csv` |
| 8 | USDA APHIS, bird flu in commercial and backyard flocks | Confirmed detections with date, state, flock type and birds affected | Static Scraping | `raw/usda/avian_flu_outbreak.csv`, `clean/avian_flu_outbreak.csv` |
| 9 | USDA APHIS, bird flu in wild birds | Wild-bird detections with date and state | Dynamic Scraping | `raw/usda/hpai-wild-birds.csv`, `clean/hpai_wild_birds_clean.csv` |
| 10 | Census cartographic boundary file, states (2025, 1:20 million) | Shapefiles for map | Dynamic Scraping | `raw/shapes/states/` |
| 11 | USDA NASS Quick Stats | Monthly egg production by state in dozens, 2024 to 2026 | Dynamic Scraping | `raw/usda/usda_egg_production.csv` |

### How the Kroger data are collected

1.  **Counties.** The Gazetteer gives the center point of every county.
    `01.R` keeps the 2,399 counties in the 33 states where Kroger
    operates.
2.  **Stores.** For each county center, the Locations API returns up to
    50 Kroger-family stores within 100 miles, nearest first. `01.R`
    keeps the stores whose address lies in that county and takes the
    first three. Result: 1,184 stores.
3.  **Listed eggs.** At each store, the Products API is searched for
    “eggs”, two pages of 50 results. For each product it returns the
    regular and promotional price, size, brand, manufacturer claims,
    ratings, aisle, stock level and the product’s position in the
    results.
4.  **First filter.** Products whose name contains the word egg or eggs
    are kept. Items that have descriptions, such as egg noodles, rolls,
    nog, candy and chocolate, are dropped.

Requests use OAuth client credentials (the token renews itself during
long runs) and are limited to two per second. The stores belong to 18
chains: Kroger, Harris Teeter, Fred Meyer, Smith’s, Pick ’n Save,
Dillons, City Market, King Soopers, Jay C, Foods Co, Fry’s, Ralphs,
Mariano’s, Food 4 Less, Pay-Less, QFC, Baker’s and Metro Market.

### How the other sources are collected

- **Tracts and neighborhoods.** The Census Geocoder places each store in
  a census tract. The US Census provides eleven ACS variables for every
  tract in each state with a store. In ACS data, negative numbers for
  missing values are replaced with `NA`.
- **Competitors.** The USDA SNAP retailer data are filtered to the store
  types “Supermarket” and “Super Store”. Store names are matched to
  Walmart, Sam’s Club, Costco, Aldi, Target and the Kroger chains.
  `02.R` then counts these stores around each Kroger store (Step 2, item
  5).
- **Price levels.** The BEA state file is reshaped to one row per state
  and year (2024), with one column per price index. I used price levels
  that measure all items and goods only.
- **Bird flu.** Flu detections come from the APHIS dashboard and
  wild-bird detections from the APHIS wild-bird page.
- **Egg production and shapefiles.** NASS Quick Stats and the Census
  boundary file are accessed from the USDA and US Census sites.

Four sources (rows 1, 9, 10 and 11 from [Step 1: Data
acquisition](#step-1-data-acquisition)) are accessed through `selenider`
on Google Chrome. If those sites change their pages, the CSS selectors
in `01.R` will need updating.

## Step 2: Cleaning and joining

`script/02.R` combines the single-source files into one analysis file,
`analysis/kroger_analysis.csv`, with one row per store and product.

1.  **State lookup.** FIPS code and name of every state.
2.  **Bird flu by state and month.** Table-egg layer flocks only: number
    of hens lost. Number of wild bird flu detections.
3.  **Egg production by state and month.** NASS reports in dozens.
    `02.R` converts it to egg count (multiply by 12).
4.  **24-month totals.** Hens lost, wild-bird detections and eggs
    produced from November 2024 to October 2026. A state with no
    outbreak gets 0 hens lost. Production is kept only for states that
    NASS reports for all 24 months and is missing (`NA`) otherwise.
5.  **Competition.** With `sf`, each Kroger store is compared with every
    SNAP supermarket and super store outside the Kroger family: counts
    within 5 and 10 km (all stores, and Walmart, Aldi, Target and Costco
    or Sam’s Club separately within 10 km), and the great-circle
    distance to the nearest Walmart and the nearest Aldi (missing beyond
    50 km).
6.  **Merge.** Listed eggs + tract ACS data + state lookup + 2024 price
    parities (all items and goods) + bird-flu and production totals +
    competition measures.
7.  **Shell eggs only.** Keeps listed eggs whose size gives a count (for
    example “12 ct”), whose name mentions egg and that have a regular
    price. Drops liquid eggs, egg whites, hard-boiled and peeled eggs,
    egg bites, wraps, scrambles, kits, sandwiches, salads, snacks,
    substitutes, frozen products, and duck and quail eggs.
8.  **New variables.** Price per dozen (regular price / eggs in the
    carton × 12), income in \$1,000s, egg size, shell color and
    production type.
    - Production type is read from the product name and claims, in this
      order: **pasture-raised** if the name says pasture; **organic** if
      the package carries an organic claim or the name says organic;
      **free-range**; **cage-free**; otherwise **conventional**.

## Step 3: Analysis

`script/03.R` reads the analysis file and saves every table and figure.

**Variables added in `03.R`**

| Variable | Definition |
|:---|:---|
| `store_brand` | `TRUE` if the brand is one of Kroger’s own labels: Kroger, Simple Truth, Simple Truth Organic, Private Selection, Harris Teeter, QFC, Simply Roundy’s, King Soopers City Market, Fred Meyer |
| `kosher`, `gmo_free` | Kosher or non-GMO claim in the manufacturer declarations |
| `on_promo`, `discount` | `TRUE` if the product has a promotional price. discount = 1 - promotional / regular price |
| `stockout` | `TRUE` if the stock level is “temporarily out of stock” (missing when the API gives no stock level) |
| `position` | Rank of listed eggs among the store’s shell-eggs in search order (1 = first) |
| `inc_q` | Quartile of tract median income across stores (Q1 = lowest, and cutoffs \$55.1, \$70.8, \$95.1 thousand) |
| `lost_share` | Hens lost as a percent of the state’s average flock. flock = eggs produced / (24 months × 24.2 eggs per hen per month, per USDA rate of lay calculation) |
| `other_10km` | Competitors within 10 km other than Walmart, Aldi, Target and warehouse clubs (Sam’s and Costco) |

A store-level table (one row per store) adds the number of products
listed, the number and mean price of premium cartons (free-range,
organic or pasture-raised), the cheapest 12-egg carton, and the shares
of listed eggs out of stock and on sale.

**Descriptive tables** (`analysis/desc_tables/`)

| File | What it shows |
|:---|:---|
| [`table1.png`](analysis/desc_tables/table1.png) | By production type: median store-brand and national-brand price per dozen, store-brand saving, share on sale, share out of stock |
| [`table2.png`](analysis/desc_tables/table2.png) | Mean, SD and median of neighborhood, competition, price-level, egg-shelf, bird-flu and egg-production variables, one row per store |
| [`table3.png`](analysis/desc_tables/table3.png) | Correlations among neighborhood traits, competition, stockouts and the cheapest dozen, one row per store |
| [`table4.png`](analysis/desc_tables/table4.png) | Correlations among bird flu, egg supply, price levels and stockouts, one row per state |

**Figures** (`analysis/figures/`)

| File | What it shows |
|:---|:---|
| [`fig1.png`](analysis/figures/fig1.png) | Price per dozen by production type, store brands and national brands (box plots) |
| [`fig2.png`](analysis/figures/fig2.png) | Cheapest dozen, mean premium price and share out of stock by tract-income quartile (means with 95% confidence intervals) |
| [`fig3.png`](analysis/figures/fig3.png) | Cheapest and premium prices by the number of Walmart, Aldi, Target and warehouse-club stores within 10 km |
| [`fig4.png`](analysis/figures/fig4.png) | Price difference of each egg trait from a reference carton in the same chain and state (Regression table 2 as a figure; 95% intervals clustered by product and state) |
| [`fig5.png`](analysis/figures/fig5.png) | By state: the same carton’s price against its average across all stores, hens lost as a percent of the flock, wild-bird detections |
| [`fig6.png`](analysis/figures/fig6.png) | Last two digits of regular prices, national brands and store brands |
| [`fig7.png`](analysis/figures/fig7.png) | Map of each store’s cheapest 12-egg carton, lower 48 states |

**Regression tables** (`analysis/reg_tables/`, estimated with `fixest`)

| File | Outcome | Main regressors | Fixed effects | Standard errors |
|:---|:---|:---|:---|:---|
| [`_table1.png`](analysis/reg_tables/_table1.png) | Log price per dozen | Log tract income, log tract population, counts of Walmart, Aldi, Target, warehouse-club and other stores within 10 km | Product (UPC), chain, state | Clustered by state |
| [`_table2.png`](analysis/reg_tables/_table2.png) | Log price per dozen | Production type, shell color, egg size, eggs per carton, store brand, kosher and non-GMO claims | Chain, state | Clustered by product and state |
| [`_table3.png`](analysis/reg_tables/_table3.png) | Log search position | Store brand, tract-income quartile, production type, log price per dozen, on sale, out of stock | Chain, state | Clustered by product and state |

## Results gallery

<table>
  <tr>
    <td width="50%" valign="top"><img src="analysis/figures/fig1.png" alt="Box plots of price per dozen by production type and brand"><br><sub><b>Figure 1.</b> Price per dozen by production type and brand.</sub></td>
    <td width="50%" valign="top"><img src="analysis/figures/fig2.png" alt="Cheapest dozen, premium price and stockouts by income quartile"><br><sub><b>Figure 2.</b> Cheapest dozen, premium price and stockouts by tract-income quartile.</sub></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><img src="analysis/figures/fig3.png" alt="Prices by the number of nearby discount and club stores"><br><sub><b>Figure 3.</b> Prices and nearby Walmart, Aldi, Target and club stores.</sub></td>
    <td width="50%" valign="top"><img src="analysis/figures/fig4.png" alt="Price differences by egg trait within the same chain and state"><br><sub><b>Figure 4.</b> What each egg trait adds to the price, within the same chain and state.</sub></td>
  </tr>
  <tr>
    <td width="50%" valign="top"><img src="analysis/figures/fig5.png" alt="State prices, hens lost and wild-bird detections"><br><sub><b>Figure 5.</b> Same-carton prices, hens lost and wild-bird detections by state.</sub></td>
    <td width="50%" valign="top"><img src="analysis/figures/fig6.png" alt="Shares of price endings for national and store brands"><br><sub><b>Figure 6.</b> Price endings for national and store brands.</sub></td>
  </tr>
</table>

## Repository structure

``` text
egg_price_analysis/
├── egg_price_analysis.Rproj
├── README.Rmd
├── README.md
├── LICENSE
├── script/ 
│   ├── 01.R 
│   ├── 02.R 
│   └── 03.R
├── raw/ 
│   ├── kroger/ 
│   ├── census/
│   ├── usda/
│   ├── bea/
│   └── shapes/states/
├── clean/
└── analysis/
    ├── kroger_analysis.csv
    ├── desc_tables/
    ├── figures/
    └── reg_tables/
```

## How to reproduce

### 1. Requirements

- **R 4.5 or later** (built with R 4.5.2) and **RStudio**.
- **Google Chrome.** `01.R` uses it for the browser steps (`selenider`,
  `chromote`), and `03.R` uses it to save tables as PNG (`webshot2`).
- **LaTeX** for the regression-table PNGs: `fixest` compiles each table
  with LaTeX and converts it to PNG with `pdftools`. Install TinyTeX
  once with `tinytex::install_tinytex()`.
- **pacman**: `install.packages("pacman")`. Each script loads its
  packages with `pacman::p_load()`, which also installs any that are
  missing.
- **The following additional packages:** `tidyverse`, `httr2`, `rvest`,
  `XML`, `jsonlite`, `janitor`, `stringi`, `lubridate`, `usethis`, `sf`,
  `units`, `fixest`, `modelsummary`, `tinytable`, `broom`, `scales`,
  `RColorBrewer`, `xml2`

### 2. API keys

- Kroger client ID and secret API keys.
- US Census API key.

### 3. Run the pipeline

1.  Open `egg_price_analysis.Rproj`. RStudio sets the working directory
    to the project folder, so every path in the scripts is relative.
2.  Run the scripts in order:

| Script        | Internet | What to expect                                  |
|:--------------|:---------|:------------------------------------------------|
| `script/01.R` | Yes      | Takes more than an hour and a half.             |
| `script/02.R` | No       | Rebuilds `analysis/kroger_analysis.csv`.        |
| `script/03.R` | No       | Rebuilds every table and figure in `analysis/`. |

### 4. Reproduce the results without scraping

The raw and clean files from my December 3, 2026 scrape are included, so
you can replicate every result using `02.R` and `03.R` scripts.

## Data dictionary

`analysis/kroger_analysis.csv` has one row per store and product (38,171
rows).

<details>
<summary><b>Show all variables</b></summary>

| Variable | Description | Source |
|:---|:---|:---|
| **Identifiers** |  |  |
| `location_id` | Kroger store ID | Kroger API |
| `product_id` | Kroger product ID | Kroger API |
| `upc` | Universal Product Code | Kroger API |
| `search_rank` | Position in the store’s search results for “eggs” before any filtering (1 = first) | Kroger API |
| **Product** |  |  |
| `brand` | Brand name | Kroger API |
| `description` | Product descriptions | Kroger API |
| `desc` | Product descriptions in lower case (used by the text rules) | `02.R` |
| `receipt_description` | Descriptions printed on receipts | Kroger API |
| `category_3` | Product category labels | Kroger API |
| `country_origin` | Country of origin | Kroger API |
| `size` | Package size as listed (for example “12 ct”) | Kroger API |
| `n_eggs` | Eggs per carton, derived from `size` | `02.R` |
| `egg_size` | jumbo, extra large, large, medium, or unknown | `02.R` |
| `color` | brown, white, or other (not stated) | `02.R` |
| `tier` | Production type: conventional, cage_free, free_range, organic, pasture | `02.R` |
| `cage_free` | `TRUE` if the name mentions cage-free, free-range, pasture-raised or organic (input to `tier`) | `01.R` |
| `declaration_1`, `declaration_2` | First two manufacturer declarations (for example Kosher, GMO Free) | Kroger API |
| `non_gmo` | Non-GMO flag | Kroger API |
| `organic_claim_name` | Organic claim text | Kroger API |
| `snap_eligible` | `TRUE` if the product can be bought with SNAP | Kroger API |
| `avg_rating`, `n_reviews` | Average customer rating and number of reviews | Kroger API |
| `aisle` | Aisle description in the store | Kroger API |
| **Price and stock** |  |  |
| `price_regular` | Regular price of the carton (USD) | Kroger API |
| `price_promo` | Promotional price. Missing when the product is not on sale | Kroger API |
| `price_national`, `promo_national` | Kroger’s national regular and promotional price for the product | Kroger API |
| `price_dozen` | Regular price per dozen: `price_regular / n_eggs * 12` | `02.R` |
| `stock_level` | HIGH, LOW or TEMPORARILY_OUT_OF_STOCK. Missing for 1,267 eggs | Kroger API |
| **Store and location** |  |  |
| `chain` | Kroger chain code (for example KROGER, HART, FRED, SMITHS) | Kroger API |
| `state`, `state_name` | State abbreviation and name | Kroger API, `02.R` |
| `county`, `city`, `zip_code` | Store address | Kroger API |
| `lat_lng`, `latitude`, `longitude` | Store coordinates | Kroger API |
| `tract_geoid` | 11-digit census tract of the store (ACS 2024 boundaries) | Census Geocoder |
| `county_fips` | 5-digit county FIPS code (first five digits of the tract) | `02.R` |
| **Neighborhood (ACS 2024 5-year, store’s tract)** |  |  |
| `population` | Total population (B01003_001E) | ACS |
| `median_income`, `income_k` | Median household income in USD and in \$1,000s (B19013_001E) | ACS, `02.R` |
| `median_age` | Median age (B01002_001E) | ACS |
| `hh_size` | Average household size (B25010_001E) | ACS |
| `white`, `black`, `asian` | Population by race alone (B02001_002E/3E/5E) | ACS |
| `adults_over_25` | Adults 25 and older (B15003_001E) | ACS |
| `bachelors` | people with a bachelor’s degree (B15003_022E) | ACS |
| `all_households` | All households (B22003_001E) | ACS |
| `hh_snap` | Households receiving SNAP (B22003_002E) | ACS |
| **Price level (state, 2024)** |  |  |
| `rpp_all`, `rpp_goods` | Regional price parity, all items and goods (US = 100) | BEA |
| **Bird flu and egg supply (state, November 2024 to October 2026)** |  |  |
| `layers_lost_24m` | Hens in table-egg layer with confirmed bird flu (0 = none) | USDA APHIS |
| `wild_detections_24m` | Bird-flu detections in wild birds | USDA APHIS |
| `egg_prod_24m` | Eggs produced. Missing when NASS does not report the state for all 24 months | USDA NASS |
| **Competition (SNAP supermarkets and super stores outside the Kroger family)** |  |  |
| `comp_5km`, `comp_10km` | All stores within 5 km and 10 km | USDA FNS, `02.R` |
| `walmart_10km`, `aldi_10km`, `target_10km` | Walmart, Aldi and Target stores within 10 km | USDA FNS, `02.R` |
| `club_10km` | Costco and Sam’s Club stores within 10 km | USDA FNS, `02.R` |
| `nearest_walmart_km`, `nearest_aldi_km` | Distance to the nearest Walmart and Aldi (missing beyond 50 km) | USDA FNS, `02.R` |

</details>

## Limitations

- **One day.** The Kroger data are a one-day snapshot from December 3,
  2026.
- **Store sample.** At most three stores per county (the nearest to the
  county center) enter the sample. It covers 1,137 stores in 33 states
  rather than every Kroger-family store, and counties with many stores
  are represented by three.
- **Stock level.** The API gives no stock level for 1,267 eggs. Stockout
  shares count only the listed eggs that have a stock level.
- **Geography.** Neighborhood traits describe the store’s own census
  tract, not where its shoppers live. Bird flu, egg production and price
  levels are state-level.
- **Competitors.** Only SNAP-authorized stores of type “Supermarket” or
  “Super Store” count.
- **Description, not causation.** The correlations and regressions
  describe patterns on one day. This analysis, hence, does not
  essentially show/identify causal effects.

## Data sources and terms of use

| Source | Data used |
|:---|:---|
| [Kroger Developer API](https://developer.kroger.com) | Stores, eggs listed |
| [U.S. Census Bureau](https://www.census.gov) | Gazetteer, Geocoder, ACS 2024 5-year, cartographic boundaries |
| [USDA FNS](https://services1.arcgis.com/RLQu0rK7h4kbsBq5/arcgis/rest/services/snap_retailer_location_data/FeatureServer/0) | SNAP retailer locations |
| [USDA APHIS](https://www.aphis.usda.gov/livestock-poultry-disease/avian/avian-influenza/hpai-detections/commercial-backyard-flocks) | Bird flu in hens and in [wild birds](https://www.aphis.usda.gov/livestock-poultry-disease/avian/avian-influenza/hpai-detections/wild-birds) |
| [USDA NASS](https://www.nass.usda.gov/Surveys/Guide_to_NASS_Surveys/Chickens_and_Eggs/index.php) | Monthly egg production by state |
| [BEA](https://apps.bea.gov/regional/zip/SARPP.zip) | Regional price parities by state |

Census, USDA and BEA data are U.S. government works in the public
domain. The Kroger data come from the Kroger Developer API and remain
subject to Kroger’s API terms of use.

## License

The code is licensed under the [MIT License](LICENSE).

## Disclaimer

The claims and results in this work are my own, and this work is not
affiliated with or sponsored by any institution.

## Contact

Contact me for any issues, questions, or comments through this
[Issues](../../issues) page.

Data come from the Kroger Developer API, the U.S. Census Bureau, the
USDA (FNS, APHIS and NASS) and the Bureau of Economic Analysis.
