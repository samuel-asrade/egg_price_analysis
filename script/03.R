
################################################################################
################################################################################
############################# DATA ANALYSIS ####################################





# load packages
pacman::p_load(tidyverse, broom, fixest, modelsummary, sf, RColorBrewer, webshot2, 
               scales, tinytable, tinytex, pdftools)



dir.create("analysis/desc_tables", showWarnings = FALSE)
dir.create("analysis/reg_tables", showWarnings = FALSE)
dir.create("analysis/figures", showWarnings = FALSE)





eggs <- read_csv("analysis/kroger_analysis.csv")



# kroger store brands
store_brands <- c("Kroger", "Simple Truth", "Simple Truth Organic",  "Private Selection", "Harris Teeter",  
                   "QFC", "Simply Roundy's", "King Soopers City Market", "Fred Meyer")
                   


# egg types
tier_lv  <- c("conventional", "cage_free", "free_range", "organic", "pasture")


# income quartiles for each location id
inc_cut  <- quantile(distinct(eggs, location_id, income_k)$income_k, c(0.25, 0.50, 0.75))


eggs <- eggs |>
  mutate(tier = factor(tier, levels = tier_lv),       # categorize and order egg tiers by their price
         claim  = coalesce(str_c(declaration_1, declaration_2, sep = "; "), # both declarations; non NA
                                declaration_1, declaration_2, "none"),     # either one; either or all NA
         kosher = str_detect(claim, "Kosher"),
         gmo_free = str_detect(claim, "GMO Free") | coalesce(non_gmo, FALSE), # non-GMO, from either source
         store_brand = brand %in% store_brands,         # label kroger's own brands
         brand_type  = if_else(store_brand, "store brand", "national brand"),
         on_promo = !is.na(price_promo), pack = factor(n_eggs),     # number of eggs sold in one pack
         color = case_when(str_detect(desc, "brown") ~ "brown", str_detect(desc, "white") ~ "white", TRUE ~ "other"),
         egg_size  = coalesce(str_extract(desc, "jumbo|extra.large|large|medium"), "unknown"),
         discount = if_else(on_promo, 1 - price_promo / price_regular, 0), # percentage of discount for eggs on promo
         stockout = stock_level == "TEMPORARILY_OUT_OF_STOCK",
         other_10km = comp_10km - walmart_10km - aldi_10km - target_10km - club_10km,
         egg_prod_24m = na_if(egg_prod_24m, 0),  # 0 changed to NA 
         lost_share = if_else(layers_lost_24m == 0, 0, 100 * layers_lost_24m / (egg_prod_24m / (24 * 24.2))),  # share lost and no hens lost to 0
         inc_q = cut(income_k, c(-Inf, inc_cut, Inf),              # classify stores into equal income quartiles by location_id
                           labels = c("Q1", "Q2", "Q3", "Q4"))) |>            # Q1 = poorest
  mutate(position = min_rank(search_rank), .by = location_id)


# group and summarise based on store and its surrounding characteristics 
stores <- eggs |>
  group_by(location_id, chain, state, income_k, inc_q, population, rpp_all, comp_10km, 
          walmart_10km, aldi_10km, target_10km, club_10km, latitude, longitude,
           rpp_goods, hh_snap, all_households, adults_over_25, bachelors, white, black, 
           asian, median_age, hh_size, layers_lost_24m, wild_detections_24m, egg_prod_24m) |> 
  summarise(n_products = n_distinct(upc),
            n_premium = n_distinct(upc[tier %in% c("free_range", "organic", "pasture")]), # premium cartons
            prem_price = mean(price_dozen[tier %in% c("free_range", "organic", "pasture")]),
            cheapest = min(price_dozen[n_eggs == 12]), # cheapest egg for 12 eggs carton
            share_stockout = mean(stockout, na.rm = TRUE),     # share of listings out of stock
            share_promo = mean(on_promo),     # share of listings on sale
            .groups = "drop") |>
  mutate(other_10km = comp_10km - walmart_10km - aldi_10km -    # competitors other than Walmart, Aldi, Target and clubs
           target_10km - club_10km) |> 
  as.data.frame()


# Income quartiles and statistics
eggs |>
  select(inc_q, income_k) |>
  group_by(inc_q) |>
  summarise(n = n(),
            across(income_k, list(
              min = \(x) min(x, na.rm = T),
              median = \(x) median(x, na.rm = TRUE),
              max = \(x) max(x, na.rm = T))))


################################################################################
# Descriptive tables
################################################################################


# Table 1: Egg prices by production type and brand
table1 <- eggs |>
  mutate(tier = fct_recode(tier, "Conventional" = "conventional", "Cage-Free" = "cage_free",
                           "Free-Range" = "free_range", "Organic" = "organic", "Pasture-Raised" = "pasture"),
         tier = fct_relevel(tier, "Conventional", "Cage-Free", "Free-Range", "Organic", "Pasture-Raised")) |>
  group_by(tier) |>
  summarise(n = n(),
            store = median(price_dozen[brand_type == "store brand"], na.rm = TRUE),       # store-brand median $/dozen
            national = median(price_dozen[brand_type == "national brand"], na.rm = TRUE), # national-brand median $/dozen
            sale = mean(on_promo, na.rm = TRUE),
            mean_stockout = mean(stockout, na.rm = TRUE)) |>
  transmute("Egg type" = tier,
          "Share of eggs" = str_c(comma(n), " (",percent(n / sum(n), accuracy = 1), ")"), 
          "Store brand ($/doz)" = dollar(store, accuracy = 0.01),
          "National brand ($/doz)" = dollar(national, accuracy = 0.01),
          "Store-brand saving" = percent(1 - store / national, accuracy = 1), # how much cheaper the store brand is
          "On sale" = percent(sale, accuracy = 1),
          "Out of stock" = percent(mean_stockout, accuracy = 1))

datasummary_df(table1,
               output = "analysis/desc_tables/table1.png",
               title = "Egg prices by production type and brand",
               notes = str_c("Summary statistics of eggs across ", comma(nrow(eggs)), " online listings at ", 
                             comma(n_distinct(eggs$location_id)), " Kroger stores. "))



# Table 2: stores and their neighborhoods

table2_data <- stores |>
  transmute("Median household income ($1,000)" = income_k, "Population (1,000)" = population / 1000,
            "Households on SNAP (%)" = 100 * hh_snap / all_households, "Adults 25+ with a bachelor's (%)" = 100 * bachelors / adults_over_25,
            "White (%)" = 100 * white / population, "Black (%)" = 100 * black / population, "Asian (%)" = 100 * asian / population,
            "Median age" = median_age, "Household size" = hh_size, "Walmart" = walmart_10km, "Aldi" = aldi_10km,
            "Target" = target_10km, "Costco / Sam's Club" = club_10km, "Other food stores" = other_10km, "All items (US = 100)" = rpp_all,
            "Premium cartons listed" = n_premium, "Cheapest dozen ($)" = cheapest, "Listings out of stock (%)" = 100 * share_stockout, 
            "Listings on sale (%)" = 100 * share_promo, "Layer hens lost (millions)" = layers_lost_24m / 1e6, "Wild-bird detections" = wild_detections_24m,
            "Eggs produced (billions)" = egg_prod_24m / 1e9)


datasummary(All(table2_data) ~ Mean + SD + Median,
            data = table2_data, fmt = 2, output = "tinytable",
            title = "Kroger stores and their neighborhoods",
            notes = "One row per store. Tract data: ACS 5-year; price levels: BEA 2024 state RPP; bird flu and egg production: state totals, Nov 2024 to Oct 2026.") |> 
  group_tt(i = list("Neighborhood (census tract)" = 1, "Competitors within 10 km" = 10,
                    "Price level (state, 2024)" = 15, "Egg shelf (store)" = 16,
                    "Bird flu and egg production, Nov 2024 to Oct 2026 (state)" = 20)) |>
  save_tt("analysis/desc_tables/table2.png", overwrite = TRUE)




# Table 3: correlation table

pal <- colorRampPalette(c("#D6604D", "white", "#4393C3"))(201)  # 201 shades: r = -1 red, 0 white, +1 blue

table3 <- eggs |> 
  summarise(.by = c(location_id, income_k, population, white, black, asian, bachelors,
                    adults_over_25, hh_snap, all_households, median_age, hh_size, comp_10km), 
            cheapest = min(price_dozen[n_eggs == 12]), products = n(), 
            share_stockout = mean(stockout, na.rm = TRUE)) |>
  transmute("Income (USD 1,000)" = income_k, "College degree share" = bachelors / adults_over_25,
            "SNAP share" = hh_snap / all_households, "Black share" = black / population,
            "Asian share" = asian / population, "White share" = white / population,
            "Median age" = median_age, "Household size" = hh_size,
            "Competing stores within 10 km" = comp_10km, "Cheapest dozen (USD)" = cheapest,
            "Egg products listed" = products, "Share out of stock" = share_stockout)
r3 <- cor(table3, use = "pairwise.complete.obs") 
datasummary_correlation(table3, output = "tinytable",
                        title = "Correlations among neighborhood traits, competition and store egg outcomes", 
                        notes = "One row per store (1,137 Kroger stores). Traits are for the store's census tract. Cheapest dozen: lowest regular price of a 12-egg carton. Egg data: December 3, 2026.") |>
  style_tt(i = 1:nrow(r3), j = 1 + 1:nrow(r3), background = pal[round(100 * r3 * lower.tri(r3)) + 101]) |> 
  save_tt("analysis/desc_tables/table3.png", overwrite = TRUE)



# table 4: correlation table
table4 <- eggs |> 
  summarise("Hens lost to bird flu" = first(layers_lost_24m), "Wild-bird detections" = first(wild_detections_24m), 
            "Egg production" = first(na_if(egg_prod_24m, 0)), "Price level of goods" = first(rpp_goods), 
            "Mean price per dozen" = mean(price_dozen), "Share out of stock" = mean(stockout, na.rm = TRUE), .by = state) |>
  select(-state)
r4 <- cor(table4, use = "pairwise.complete.obs")
datasummary_correlation(table4, output = "tinytable", 
                        title = "Correlations among bird flu, egg supply, price levels and stockouts",
                        notes = "One row per state (33 states). Bird flu and production: state totals, November 2024 to October 2026; production is missing for 14 states; Price level of goods: BEA regional price parity (US = 100). Egg data: December 3, 2026.") |> 
  style_tt(i = 1:nrow(r4), j = 1 + 1:nrow(r4), background = pal[round(100 * r4 * lower.tri(r4)) + 101]) |> 
  save_tt("analysis/desc_tables/table4.png", overwrite = TRUE)


################################################################################
# Figures
################################################################################


# Figure 1: Egg Prices by Production type and brand

tier_lab <- c("Conventional", "Cage-free", "Free-range", "Organic", "Pasture-raised") 

tier_col <- c("#257de0", "#f47230", "#00b894", "#f2a600", "#ee7fac")      # one colour per tier

fig1 <- eggs |>
ggplot(aes(tier, price_dozen, fill = brand_type)) +
  geom_boxplot(outlier.size = 0.3, linewidth = 0.3) +
  scale_x_discrete(labels = tier_lab) +
  scale_fill_manual(values = c("national brand" = "#f47230",
                               "store brand" = "#257de0"), name = NULL) +
  labs(title = "Egg prices by production type and brand", x = NULL, y = "Price per dozen ($)") +
  theme_minimal() +
  theme(legend.position = "top")

ggsave("analysis/figures/fig1.png", fig1, width = 11, height = 8.5, dpi = 300, bg = "white")





# Figure 2: Stockout, premium eggs, and cheapest eggs by neighborhood

fig2 <- stores |>
  pivot_longer(c(cheapest, prem_price, share_stockout),
               names_to = "measure", values_to = "value") |>
  summarise(mean = mean(value, na.rm = TRUE),
            se = sd(value, na.rm = TRUE) / sqrt(sum(!is.na(value))),
            .by = c(inc_q, measure)) |>
  ggplot(aes(inc_q, mean, group = 1)) +
  geom_line(color = "grey75") +
  geom_pointrange(aes(ymin = mean - 1.96 * se, ymax = mean + 1.96 * se),  # mean with its 95% CI bar
                  color = "grey15", size = 0.3) +
  facet_wrap(~ measure, scales = "free_y",
             labeller = as_labeller(c(cheapest = "Cheapest Egg Price (per dozen)",
                                      prem_price = "Average Premium Egg Price (per dozen)",
                                      share_stockout = "Listings out of stock"))) +
  scale_y_continuous(labels = \(x) if (all(x < 1, na.rm = TRUE)) percent(x) # values under 1 shown as percent
                     else dollar(x)) +                 #   prices shown with dollars
  labs(x = "Income quartile of the store's tract (Q1 = poorest)", y = NULL,
       caption = "Premium = free-range, organic and pasture-raised cartons. Points = mean across stores; bars = 95% confidence interval.") +
  theme_minimal() +
  theme(strip.text = element_text(face = "bold", hjust = 0),
        panel.grid.minor = element_blank(),
        plot.caption = element_text(hjust = 0, color = "grey30"))
fig2

ggsave("analysis/figures/fig2.png", fig2, width = 10, height = 4, dpi = 300, bg = "white") 





# Figure 3: Egg prices and number of nearby retailers

fig3 <- stores |>
  pivot_longer(c(walmart_10km, aldi_10km, target_10km, club_10km),
               names_to = "retailers", values_to = "n_retailers") |>
  pivot_longer(c(cheapest, prem_price),
               names_to = "measure", values_to = "price") |> 
  mutate(n_retailers = factor(pmin(n_retailers, 3), levels = 0:3,
                              labels = c("0", "1", "2", "3+"))) |> 
  group_by(measure, retailers, n_retailers) |>
  summarise(mean = mean(price, na.rm = TRUE),
            se = sd(price, na.rm = TRUE) / sqrt(sum(!is.na(price))),
            stores = sum(!is.na(price)),
            .groups = "drop") |>     # one row per price x retailer x count
  ggplot(aes(n_retailers, mean, color = measure)) +
  geom_pointrange(aes(ymin = mean - 1.96 * se, ymax = mean + 1.96 * se),     # mean with its 95% CI bar
                  size = 0.35) +
  facet_grid(measure ~ retailers, scales = "free_y", switch = "y",   # price type in rows, retailer in columns, own y-axis per row
             labeller = labeller(measure = c(cheapest = "Cheapest Egg per dozen",
                                             prem_price = "Premium Egg per dozen (average)"),
                                 retailers = c(aldi_10km = "Aldi",
                                               club_10km = "Costco / Sam's Club",
                                               target_10km = "Target",
                                               walmart_10km = "Walmart"))) +
  scale_y_continuous(labels = label_dollar()) +
  scale_color_manual(values = c(cheapest = "#0072B2", prem_price = "#D55E00"), guide = "none") +
  labs(x = "Number of retailers within 10 km of the Kroger store", y = NULL,
       caption = "Premium = free-range, organic and pasture-raised cartons. Points = mean across stores; bars = 95% confidence interval.") +
  theme_minimal() +
  theme(strip.text = element_text(face = "bold"),
        strip.placement = "outside",      # row titles outside the y-axis
        panel.grid.minor = element_blank(),       # no minor grid lines
        plot.caption = element_text(hjust = 0, color = "grey30"))     # caption left-aligned, grey
fig3
ggsave("analysis/figures/fig3.png", fig3, width = 10, height = 5.5, dpi = 300, bg = "white") 




# Figure 4: effects of egg attributes on prices

eggs_h <- eggs |>
  mutate(tier = fct_recode(tier, "Conventional" = "conventional", "Cage-Free" = "cage_free",
                           "Free-Range" = "free_range", "Organic" = "organic", "Pasture-Raised" = "pasture"),
         tier = fct_relevel(tier, "Conventional"),    # egg types compared with conventional
         color = fct_relevel(color, "white"),    # as a reference
         egg_size = fct_infreq(egg_size), n_eggs = fct_infreq(factor(n_eggs)))

# kind of hedonic fixed effects regression
regress <- feols(log(price_dozen) ~ tier + store_brand + color + egg_size + n_eggs + kosher + gmo_free | chain + state,
                 data = eggs_h, cluster = ~ upc + state)

fig4 <- tidy(regress, conf.int = TRUE) |>               # coefficients with 95% CIs
  filter(!term %in% c("kosherTRUE", "gmo_freeTRUE")) |>
  mutate(across(c(estimate, conf.low, conf.high), \(b) 100 * (exp(b) - 1)), # log points -> % price difference
         group = str_extract(term, "^(tier|store_brand|color|egg_size|n_eggs)"), 
         level = str_remove(term, group),     # level within the attribute
         level = case_when(group == "store_brand" ~ "Store brand", 
                           level %in% c("other", "unknown") ~ "Not stated", .default = str_to_sentence(level)),
         group = factor(group, levels = c("tier", "store_brand", "color", "egg_size", "n_eggs"))) |>
  ggplot(aes(estimate, fct_reorder(level, estimate))) +     # % difference on x, levels on y
  geom_vline(xintercept = 0, color = "grey60") + 
  geom_pointrange(aes(xmin = conf.low, xmax = conf.high),
                  color = "grey15", size = 0.3) +
  facet_grid(group ~ ., scales = "free_y", space = "free_y",
             labeller = as_labeller(c(tier = "Egg type", store_brand = "Brand",
                                      color = "Color", egg_size = "Size",  
                                      n_eggs = "Eggs per carton"))) + 
  labs(x = "Price per dozen compared with the reference carton in the same chain and state (%)", y = NULL,
       caption = "Reference: conventional, national brand, white, large size, 12 eggs, no kosher or non-GMO claim.\nChain and state fixed effects; 95% CIs clustered by product and state.") +
  theme_minimal() + 
  theme(strip.text.y = element_text(angle = 0, hjust = 0, face = "bold"),
        plot.caption = element_text(hjust = 0, color = "grey30"))

ggsave("analysis/figures/fig4.png", fig4, width = 10, height = 5.5, dpi = 300, bg = "white") 


# Figure 5: bird flu and prices across states
state_fig <- eggs |>
  filter(!is.na(price_dozen)) |>
  filter(n_distinct(state) >= 2, .by = upc) |>
  mutate(rel_price = price_dozen / mean(price_dozen), .by = upc) |>  # relative price
  summarise(price = 100 * (mean(rel_price) - 1), stores = n_distinct(location_id),  # average percentage difference of relative to overall mean price
            layers_lost = first(layers_lost_24m), wild = first(wild_detections_24m),
            lost_share = first(lost_share), egg_prod_24m = first(egg_prod_24m), .by = c(state, state_name)) |>
  mutate(flock = egg_prod_24m / (24 * 24.2), row = fct_reorder(str_c(state_name, " (", stores, ")"), price))

# sub-title for each panel
panels <- c(price = "Same carton: % above or below its average across all Kroger stores",
            lost_share = "Laying hens lost to bird flu, Nov 2024 to Oct 2026, as % of the state's flock",
            wild = "Bird flu detections in wild birds, Nov 2024 to Oct 2026")

fig5 <- state_fig |>
  pivot_longer(c(price, lost_share, wild), names_to = "panel", values_to = "value") |>
  mutate(panel = factor(panels[panel], levels = panels)) |> 
  ggplot(aes(value, row)) + 
  geom_vline(xintercept = 0, color = "grey60") +                             # zero line in every panel
  geom_segment(data = \(d) filter(d, panel == panels["price"]), aes(x = 0, xend = value, yend = row), color = "grey75") +
  geom_point(data = \(d) filter(d, panel == panels["price"]), color = "grey15", size = 2) +
  geom_col(data = \(d) filter(d, panel == panels["lost_share"], !is.na(value)), fill = "grey30", width = 0.65) +
  geom_text(data = \(d) filter(d, panel == panels["lost_share"], value > 0), 
            aes(label = str_c(round(value), "%")), hjust = -0.15, size = 2.8, color = "grey20") +
  geom_col(data = \(d) filter(d, panel == panels["wild"]), fill = "grey75", width = 0.65) + 
  geom_text(data = \(d) filter(d, is.na(value)), aes(x = 0, label = "n/a"), hjust = -0.2, size = 2.8, color = "grey45") + 
  scale_x_continuous(expand = expansion(mult = c(0.03, 0.15))) +
  facet_wrap(~ panel, nrow = 1, scales = "free_x", labeller = label_wrap_gen(30)) +
  labs(x = NULL, y = NULL, caption = str_c("States ordered by the first panel. (n) = Kroger stores in the state. ",
                       "n/a = NASS does not report the state separately.\n",
                       "Flock = eggs produced over the 24 months / (24 months x 24.2 eggs per hen per month, ",
                       "USDA rate of lay). Above 100% = more hens lost than the state's average flock.")) +
  theme_minimal() +
  theme(panel.grid.major.y = element_blank(), panel.grid.minor = element_blank(),
        strip.text = element_text(hjust = 0, face = "bold"), plot.caption = element_text(hjust = 0, color = "grey30"))
fig5
ggsave("analysis/figures/fig5.png", fig5, width = 11, height = 8.5, dpi = 300, bg = "white")




# Figure 6: share of prices endings: pricing strategy
fig6 <- eggs |>
  count(store_brand, cents = round(100 * price_regular) %% 100) |>  # ending as a number (2.99 to 99) per brand type
  mutate(share = n / sum(n), .by = store_brand,  # share within each brand type
         brand = if_else(store_brand, "Store brands (Kroger's own labels)",  
                         "National brands")) |>
  ggplot(aes(cents, share, color = brand)) +
  geom_segment(aes(xend = cents, yend = 0), linewidth = 0.9) +   # a thin needle instead of a bar
  geom_point(size = 1.8) +     # dot on top of each needle
  geom_text(data = \(d) filter(d, share >= 0.05),    # label endings with 5%+ of listings
            aes(label = str_c(sprintf(".%02d", cents), "\n", round(100 * share), "%")),  # attach percentage
            vjust = -0.3, size = 3, color = "grey20", lineheight = 0.9) + 
  facet_wrap(~ brand, ncol = 1) +   # national on top, store brands below
  scale_color_manual(values = c("National brands" = "#f47230", "Store brands (Kroger's own labels)" = "#257de0"), guide = "none") +
  scale_x_continuous(breaks = seq(9, 99, 10), labels = \(x) sprintf(".%02d", x), limits = c(0, 99)) + #   written as cents
  scale_y_continuous(labels = label_percent(), expand = expansion(mult = c(0, 0.3))) +
  labs(x = "Last two digits of the regular price", y = "Share of listings", 
       caption = str_c("Regular prices of 38,171 egg listings at 1,137 Kroger stores, Dec 3, 2026. ",
                       "95% end in 9; only 24 of the 100 possible endings appear.")) +
  theme_minimal() +
  theme(panel.grid.minor = element_blank(), panel.grid.major.x = element_blank(),
        strip.text = element_text(face = "bold", hjust = 0), plot.caption = element_text(hjust = 0, color = "grey30"))
fig6
ggsave("analysis/figures/fig6.png", fig6, width = 9, height = 5.5, dpi = 300, bg = "white") 





# figure 7: Map of the price floor

# exclude Alaska, Hawaii, and Puerto Rico
us_state_20m <- st_read("raw/shapes/states", quiet = TRUE) |>
  filter(!STUSPS %in% c("AK", "HI", "PR"))          # lower 48 + DC

floor_pal <- c(rev(brewer.pal(9, "Blues")[c(6, 9)]), "grey60",
               brewer.pal(9, "Oranges")[c(6, 9)])

store_pts <- stores |>
  filter(state != "AK") |> 
  mutate(floor_bin = cut(cheapest, c(-Inf, 1.59, 1.79, 1.89, 2.09, Inf), labels = c("under 1.59", "1.59 to 1.69", "1.79", # 90, 397 and 431 stores
                                    "1.89 to 1.99", "2.09 or more"), right = FALSE)) |>                                # [a, b): each class starts at its lower break
  st_as_sf(coords = c("longitude", "latitude"), crs = 4326)           # WGS 84 lon/lat


fig7 <- ggplot() +
  geom_sf(data = st_transform(us_state_20m, 5070), fill = "#f4f4f4", color = "white", linewidth = 0.3) + # grey states, Albers
  geom_sf(data = st_transform(store_pts, 5070), aes(color = floor_bin), size = 1) + 
  scale_color_manual(values = floor_pal, name = "Cheapest dozen ($)") +
  labs(title = "The cheapest dozen eggs at 1,128 Kroger-family stores",
       subtitle = "Lowest regular price of a 12-egg carton, December 3, 2026.\nBlue: below the median price ($1.79). Grey: at the median. Orange: above it.",
       caption = "Data: Kroger website. Lower 48 states; 9 stores in Alaska not shown.") + # source
  guides(color = guide_legend(nrow = 1, override.aes = list(size = 5))) +
  theme_void() +
  theme(plot.title = element_text(face = "bold", size = 18),
        plot.subtitle = element_text(color = "grey35", margin = margin(t = 4, b = 6)),
        plot.caption = element_text(color = "grey50", size = 9, hjust = 1),
        plot.title.position = "plot",
        legend.position = "bottom",
        plot.margin = margin(14, 14, 10, 14))

ggsave("analysis/figures/fig7.png", fig7, width = 9, height = 6.5, dpi = 300, bg = "white")

################################################################################
# Regression
################################################################################


# labels for the three models only; reset = TRUE drops every older label
setFixest_dict(c("log(price_dozen)" = "Log price per dozen", "log(position)" = "Log search position", "log(income_k)" = "Log tract income",
                 "log(population)" = "Log tract population", walmart_10km = "Walmarts (10 km)", aldi_10km = "Aldis (10 km)", 
                 target_10km = "Targets (10 km)", club_10km = "Costco or Sam's Club (10 km)", other_10km = "Other grocers (10 km)", 
                 on_promoTRUE = "On sale", stockoutTRUE = "Out of stock", store_brandTRUE = "Store brand", kosherTRUE = "Kosher",
                 gmo_freeTRUE = "Non-GMO", tier = "Egg type", cage_free = "Cage-free", free_range = "Free-range", organic = "Organic",
                 pasture = "Pasture-raised", color = "Shell color", brown = "Brown", other = "Not stated", egg_size = "Egg size", medium = "Medium",
                 "extra large" = "Extra large", jumbo = "Jumbo", unknown = "Not stated", pack = "Eggs per carton", inc_q = "Income quartile",
                 upc = "Product", chain = "Chain", state = "State"), 
               reset = TRUE)

setFixest_etable(digits = "r3", digits.stats = "r3", se.below = TRUE, signif.code = c("***" = 0.001, "**" = 0.01, "*" = 0.05),
                 fitstat = ~ n + wr2, float = TRUE, style.tex = style.tex("base", notes.tpt.intro = "\\small\\raggedright"))


reg1 <- feols(log(price_dozen) ~ log(income_k) + log(population) + 
                walmart_10km + aldi_10km + target_10km + club_10km + other_10km |
                upc + chain + state, data = eggs, cluster = ~state)


etable(reg1, digits = "r4", tpt = TRUE, title = "Income, nearby competitors and egg prices",
       notes = str_c("One row per store and product; prices are regular (non-sale) prices. ",
                     "Store counts are within 10 km of the Kroger store; 100 times a count's coefficient is the percent price difference per additional store. ",
                     "Data: Kroger website, December 3, 2026."),
       postprocess.tex = \(x) x[!grepl("Model:", x)], export = "analysis/reg_tables/_table1.png")



reg2 <- feols(log(price_dozen) ~ i(tier, ref = "conventional") + i(color, ref = "white") + 
                i(egg_size, ref = "large") + i(pack, ref = "12") + store_brand + kosher + gmo_free |
                chain + state, data = eggs, cluster = ~upc + state)


etable(reg2, tpt = TRUE, title = "Egg traits and price (hedonic regression)",
       notes = str_c("One row per store and product; prices are regular (non-sale) prices. ", 
                     "A coefficient $b$ is a $100 \\times (e^{b} - 1)$ percent price difference from a conventional, white, large, 12-egg, national-brand carton without kosher or non-GMO claims. ", 
                     "Data: Kroger website, December 3, 2026."),
       postprocess.tex = \(x) c("\\setcounter{table}{1}", x[!grepl("Model:", x)]),
       export = "analysis/reg_tables/_table2.png")



reg3 <- feols(log(position) ~ store_brand + i(inc_q, ref = "Q1") + i(tier, ref = "conventional") + 
                log(price_dozen) + on_promo + stockout | chain + state, data = eggs, cluster = ~upc + state)

etable(reg3, tpt = TRUE, title = "Where a product appears in the store's online search",
       notes = str_c("One row per store and product. The outcome is the log of the product's position in the store's egg search results (1 = first), so a positive coefficient means further down the list. ", 
                     "Income quartiles are differences from the poorest quartile (Q1), egg types from conventional eggs. ", 
                     "Data: Kroger website, December 3, 2026."), 
       postprocess.tex = \(x) c("\\setcounter{table}{2}", x[!grepl("Model:", x)]),
       export = "analysis/reg_tables/_table3.png")

