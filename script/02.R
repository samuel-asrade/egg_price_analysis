
################################################################################
################################################################################
############################# DATA CLEANING and JOINING ########################




# load packages
pacman::p_load(lubridate, tidyverse, tidyr, janitor, stringi, sf, units)






dir.create("analysis", showWarnings = FALSE)




################################################################################
# Add some dataframes and read existing files
################################################################################

# read counties and state data and clean it
states <- read_csv("clean/2026_Gaz_counties_clean.csv", col_types = cols(.default = "c")) |>
  distinct(state_abb = state, state_fips = str_sub(fips, 1, 2)) |>   # the first two numbers of fips
  mutate(state_name = case_when(state_abb == "DC" ~ "District of Columbia",
                                state_abb == "PR" ~ "Puerto Rico",
                                TRUE ~ state.name[match(state_abb, state.abb)])) |>  # built-in state names
  select(state_fips, state_abb, state_name) |>
  arrange(state_fips)

# read files scraped from web

kroger_eggs <- read_csv("clean/clean_kroger_eggs.csv", col_types = cols(.default = "c")) |>
  clean_names() |>
  type_convert(col_types = cols(location_id="c", product_id = "c", upc ="c", zip_code = "c")) 

store_acs <- read_csv("clean/clean_store_tract_acs2024.csv", col_types = cols(.default = "c")) |>
  clean_names() |>
  type_convert(col_types = cols(location_id="c", tract_geoid = "c", state ="c", county = "c", tract = "c"))

snap_retailers <- read_csv("raw/usda/snap_retailers.csv", col_types = cols(.default = "c")) |>
  clean_names() |>
  type_convert(col_types = cols(zip_code="c", zip4 = "c", record_id ="c", object_id = "c"))

rpp_state <- read_csv("clean/clean_rpp_state.csv", col_types = cols(.default = "c")) |>
  clean_names()|>
  type_convert(col_types = cols(geo_fips="c"))

hpai_hens <- read_csv("clean/avian_flu_outbreak.csv", col_types = cols(.default = "c")) |>
  clean_names() |>
  type_convert(col_types = cols(special_id="c"))

hpai_wild_birds <- read_csv("clean/hpai_wild_birds_clean.csv", col_types = cols(.default = "c")) |>
  clean_names()

egg_prod <- read_csv("raw/usda/usda_egg_production.csv", col_types = cols(.default = "c")) |>
  clean_names() |>
  type_convert(col_types = cols(year = "c", state_ansi = "c"))


# clean hpai hen layers lost data
hpai_layers_state_month <- hpai_hens |> 
  filter(str_detect(production, "Table Egg")) |>
  inner_join(states, join_by(state == state_name)) |>   
  mutate(month = floor_date(as_date(confirmed), "month")) |>   # first day of the month (rounds down)
  group_by(state_abb, month) |>        
  summarise(layer_flocks = n(),                               
            layers_lost  = sum(birds_affected, na.rm = TRUE), 
            .groups = "drop")  

# clean wild bird hpai data
wild_birds_state_month <- hpai_wild_birds |>
  inner_join(states, join_by(state == state_name)) |>
  mutate(month = floor_date(as_date(date_detected), "month")) |> 
  group_by(state_abb, month) |>
  summarise(wild_detections = n(), .groups = "drop")

# clean egg production data
egg_prod_state_month <- egg_prod |>
  mutate(state = state.name[match(state, toupper(state.name))],
         value = 12*value,   # egg production in numbers not in dozen
         date = make_date(year, match(month, toupper(month.abb)))) |> 
  inner_join(states, join_by(state == state_name)) |>   
  group_by(state_abb, year, month, date) |>        
  summarise(egg_prod = sum(value, na.rm = TRUE), 
            .groups = "drop")

################################################################################
# Kroger Analysis
################################################################################


# Last 24 months effect of avian flu and wild detection for kroger data analysis
hpai_24m <- hpai_layers_state_month |>
  filter(between(month, as_date("2024-11-01"), as_date("2026-10-01"))) |> 
  group_by(state_abb) |> 
  summarise(layers_lost_24m = sum(layers_lost, na.rm = TRUE)) 

wild_24m <- wild_birds_state_month |>
  filter(between(month, as_date("2024-11-01"), as_date("2026-10-01"))) |>
  group_by(state_abb) |>
  summarise(wild_detections_24m = sum(wild_detections, na.rm = TRUE))

# egg production across states, Nov 2024 to Oct 2026 (same months as layers_lost_24m)
egg_prod24 <- egg_prod_state_month |>
  filter(between(date, as_date("2024-11-01"), as_date("2026-10-01"))) |>
  group_by(state_abb) |>
  summarise(egg_prod_24m = if_else(n() == 24, sum(egg_prod), NA))


# competition among nearby retailers

# convert dataframes to sf
kroger_pts <- store_acs |>
  select(location_id, latitude, longitude) |>
  st_as_sf(coords = c("longitude", "latitude"), crs = 4326)

comp_pts <- snap_retailers |>
  filter(chain != "kroger_family") |>
  select(chain, latitude, longitude) |>
  st_as_sf(coords = c("longitude", "latitude"), crs = 4326)


count_within <- function(radius_km, chains = unique(comp_pts$chain)) {     # competitors within a radius
  y <- filter(comp_pts, chain %in% chains) 
  near <- st_is_within_distance(kroger_pts, y,                             # for each store: which of them lie within the radius (sphere)
                                dist = set_units(radius_km, km))
  lengths(near)  # how many: one number per store
}

nearest_within <- function(chain_name, cap_km = 50) {           # nearest store of one chain
  y <- filter(comp_pts, chain == chain_name)
  idx <- st_nearest_feature(kroger_pts, y)
  d_km <- st_distance(kroger_pts, y[idx, ], by_element = TRUE) |> 
    set_units(km) |>
    as.numeric()
  if_else(d_km <= cap_km, d_km, NA_real_) 
}


store_competition <- tibble(
  location_id        = kroger_pts$location_id,
  comp_5km           = count_within(5),         # all competitors within 5 km
  comp_10km          = count_within(10),        # all competitors within 10 km
  walmart_10km       = count_within(10, "walmart"),    # Walmarts within 10 km
  aldi_10km          = count_within(10, "aldi"),      # Aldis within 10 km
  target_10km        = count_within(10, "target"),     # Targets within 10 km
  club_10km          = count_within(10, c("costco", "sams_club")),  # warehouse clubs within 10 km
  nearest_walmart_km = nearest_within("walmart"),   # nearest Walmart (NA beyond 50 km)
  nearest_aldi_km    = nearest_within("aldi"))       # nearest Aldi (NA beyond 50 km)


# Join kroger data with others

kroger_analysis <- kroger_eggs |>
  left_join(store_acs |> select(location_id, tract_geoid, latitude, longitude,
                                population, median_income, median_age, hh_size,
                                white, black, asian, adults_over_25, bachelors,
                                all_households, hh_snap),
            join_by(location_id)) |>
  mutate(county_fips = str_sub(tract_geoid, 1, 5), .after = tract_geoid) |>   # first five digits = county code
  left_join(states, join_by(state == state_abb)) |>
  mutate(geo_fips = str_c(state_fips, "000")) |>   # add three 0 to state fips to make joining easy
  left_join(rpp_state |> filter(year == 2024) |>
              select(geo_fips, rpp_all, rpp_goods),
            join_by(geo_fips)) |>
  select(-state_fips, -geo_fips) |>
  left_join(hpai_24m, join_by(state == state_abb)) |>
  left_join(wild_24m, join_by(state == state_abb)) |>
  left_join(egg_prod24, join_by(state == state_abb)) |>
  mutate(layers_lost_24m   = coalesce(layers_lost_24m, 0),   # fill lost value, otherwise 0 (no lost)
         wild_detections_24m = coalesce(wild_detections_24m, 0L)) |>
  left_join(store_competition, join_by(location_id))


# clean the data to filter out egg related products

not_shell <- "liquid|egg white|bites|wrap|scramble|kit|hard.?boiled|peeled|cooked|deviled|sandwich|frittata|omelet|quiche|patt|salad|pickled|snack|protein|bowl|beaters|substitute|frozen|oatmeal|duck|quail"

kroger_analysis <- kroger_analysis |>
  mutate(desc = str_to_lower(description),
         n_eggs = as.numeric(str_match(str_to_lower(size), "(\\d+)\\s*(ct|count)")[, 2])) |>  # "18 ct" to 18
  filter(!is.na(n_eggs), str_detect(desc, "egg"), !str_detect(desc, not_shell)) |>
  drop_na(price_regular) |>
  select(-any_of("in_store")) |>    # in_store is empty for every listing
  mutate(price_dozen = price_regular / n_eggs * 12,   # standardize egg price (price per dozen)
         income_k    = median_income / 1000,    # income in $1,000s
         egg_size  = coalesce(str_extract(desc, "jumbo|extra.large|large|medium"), "unknown"),
         color   = case_when(str_detect(desc, "brown") ~ "brown", str_detect(desc, "white") ~ "white", TRUE ~ "other"),
         # sort cartons into tiers
         tier = case_when(str_detect(desc, "pasture")                  ~ "pasture",
                          coalesce(organic_claim_name == "ORGANIC CLAIM AND PRINTED ON PACKAGE", FALSE) | str_detect(desc, "organic")     ~ "organic",
                          str_detect(desc, "free.range")               ~ "free_range",
                          cage_free | str_detect(desc, "cage.free")    ~ "cage_free",
                          TRUE                                        ~ "conventional"))   

write_csv(kroger_analysis, "analysis/kroger_analysis.csv") 

