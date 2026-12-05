
################################################################################
################################################################################
###################### DATA ACQISITION THROUGH WEB-SCRAPING ###################

   

                       # Scrape Date: 12/03/2026



# For some of the web-scraped data, I used API, and I encourage you to set-up an API, in order to replicate what I did.
# setup api environment



# Open egg_price_analysis.Rproj first: RStudio then sets the working directory to the project folder



# load packages
pacman::p_load(lubridate, tidyverse, jsonlite, httr2, usethis, XML, xml2, rvest, 
               stringi, tidyr, janitor, chromote, selenider)



# create folders in the main directory
dir.create("raw", showWarnings = FALSE)
dir.create("clean", showWarnings = FALSE) 
dir.create("raw/usda", showWarnings = FALSE) 
dir.create("raw/bea", showWarnings = FALSE)
dir.create("raw/kroger", showWarnings = FALSE)
dir.create("raw/census", showWarnings = FALSE)
dir.create("raw/shapes", showWarnings = FALSE)
dir.create("raw/shapes/states", showWarnings = FALSE)



################################################################################
# Download County data from US Census Website
################################################################################

# Purpose:

# this data is intended to get county fips and state data togather with latitude and longitude data of each county. 

session <- selenider_session(
  browser = "chrome",
  options = chromote_options(headless = F),   # see result
  session = "chromote",
  timeout = 10)

# prevent breaking while scraping
session$driver$Network$setUserAgentOverride(
  userAgent = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/154.0.0.0 Safari/537.36")


open_url("https://www.census.gov/en.html")
Sys.sleep(5)

# click menu
session |>
  find_element("i.o-menu-1") |>
  elem_click()
Sys.sleep(5)

# click data and maps
session |>
  find_elements("div.uscb-header-panel-mainnav-item-label") |>
  elem_find(has_text("Data & Maps")) |>
  elem_click()
Sys.sleep(5)

# click mapping files
session |>
  find_elements("a.uscb-header-panel-content-link") |>
  elem_find(has_text("Mapping Files")) |>
  elem_click()
Sys.sleep(5)

# click within census geographies to see available options
session |>
  find_elements("div.uscb-dropdown-container.uscb-layout-row") |>
  elem_find(has_text("Within Census Geographies")) |>
  elem_click()
Sys.sleep(5)

# click mapping tools
session |>
  find_elements("li.uscb-filter-parent.uscb-border-0.uscb-padding-0.uscb-padding-L-15") |>
  elem_find(has_text("Mapping Tools")) |>
  elem_click()
Sys.sleep(5)

# click with in geography data
session |>
  find_elements("div.uscb-dropdown-container.uscb-layout-row") |>
  elem_find(has_text("Within Geography Data")) |>
  elem_click()
Sys.sleep(5)

# click errata notes
session |>
  find_elements("li.uscb-filter-parent.uscb-border-0.uscb-padding-0.uscb-padding-L-15") |>
  elem_find(has_text("Errata Notes")) |>
  elem_click()
Sys.sleep(5)

# click gazetteer file user notes
session |>
  find_elements("a.uscb-list-text__item-container.cmp-list__item-link") |>
  elem_find(has_text("Gazetteer File User Notes")) |>
  elem_click()
Sys.sleep(5)

# click gazetteer files
session |>
  find_elements("a.uscb-sub-heading-2.relatedInfoList.tileLink") |>
  elem_find(has_text("Gazetteer Files")) |>
  elem_click()
Sys.sleep(5)

# click download 
file_url2 <- session |>
  find_elements("a.uscb-list-attachment__title") |>
  elem_find(has_text("Download the National Counties Gazetteer File")) |>
  elem_attr("href")
Sys.sleep(5)

# url has some error. correcting it here
file_url2

file_url2 <- paste0("https:", file_url2)

# Download directly into the folder
download.file(file_url2, destfile = "raw/census/2026_Gaz_counties_national.zip", mode = "wb")
unzip("raw/census/2026_Gaz_counties_national.zip", exdir = "raw/census")   # unzip the folder

# then clean and save the file

county_centroids <- read_delim("raw/census/2026_Gaz_counties_national.txt", delim = "|", col_types = cols(.default = "c")) |>
  clean_names() |>
  mutate(fips = geoid, state = usps, county = name,
         lat = as.numeric(intptlat), lon = as.numeric(intptlong)) |>
  select(fips, state, county, lat, lon)

write_csv(county_centroids, "clean/2026_Gaz_counties_clean.csv")


################################################################################
#  KROGER DATA
################################################################################

# Purpose and Workflow

# I am scraping data from Kroger store, where anyone can get API key and access their enormous data.
# I am scraping data on Eggs.

# Step 1: Setup which states to scrape, clean them, and then configure api token
# step 2: Scrape locations of kroger stores. Here I scraped 33 states where kroger 
          # has branch with at most three stores per county.
# step 3: Scrape prices, attributes and stock levels of egg products
  

################################################################################
# Set up api for kroger and supporting files
################################################################################


# keep states with kroger branch
kroger_states <- c("MI","OH","IN","WA","ID","CO","NM","NV","UT","AZ","OR","CA","GA","TX","TN","WI","WY",
                   "AL","AK","AR","DE","FL","IL","KS","KY","LA","MS","MT","NE","NC","SC","VA","WV")


# function to fix county name discrepancies
clean_county <- function(x) {
  x |>
    toupper() |>
    stri_trans_general("Latin-ASCII") |>     # change special Latin letters to standard letters
    str_remove(" (COUNTY|PARISH|BOROUGH|CENSUS AREA|MUNICIPALITY|CITY AND BOROUGH)$") |>
    str_squish()
}



# To map location data with us census county data
county <- read_csv("clean/2026_Gaz_counties_clean.csv") |>
  mutate(latLng = paste(lat, lon, sep = ",")) |>   # join them "lat,long"
  select(state, county_name = county, latitude = lat, longitude = lon, latLng) |>
  mutate(county_name = clean_county(county_name)) |>     # applied the above function to clean county names  
  filter(state %in% kroger_states)              # only states that have kroger store


# token for api. set-up kroger api. Once you set that up, kroger will give you id and secret number.
kroger_client <- oauth_client(        
  id    = Sys.getenv("kroger_id"),          
  secret    = Sys.getenv("kroger_secret"),
  token_url = "https://api.kroger.com/v1/connect/oauth2/token",
  auth    = "header")



################################################################################
# Download Kroger Store Data
################################################################################

#### Stores located in one county ####
stores <- function(state, county_name, latLng, latitude, longitude, n = 3) {   # three stores 
  req <- request("https://api.kroger.com/v1/locations") |>
    req_url_query(filter.latLong.near  = latLng,
                  filter.radiusInMiles = 100,
                  filter.limit         = 50) |>                 
    req_oauth_client_credentials(kroger_client, scope = "product.compact") |>    # renews token if expire while scraping
    req_user_agent("USER-EMAIL-ADDRESS") |>     # insert your email address that you used to set up kroger api
    req_throttle(rate = 2) |>         # at most 2 requests per second
    req_perform() |>
    resp_body_json()
  
  # keep only stores inside the county we want
  # this is matching state and county names from scraped data with county data we have above
  in_county <- req$data |>
    keep(\(store) identical(store$address$state, state) &&
           identical(clean_county(store$address$county %||% ""), county_name)) 
  
  if (length(in_county) == 0) return(NULL)   # no store in that county
  
  in_county |>
    head(n) |>                 # the 3 closest stores to the county center will be selected
    map(\(store) tibble(
      locationId     = store$locationId,
      storeNumber    = store$storeNumber,
      divisionNumber = store$divisionNumber,
      chain     = store$chain,
      city     = store$address$city,
      zipCode   = store$address$zipCode,
      state     = store$address$state,
      county    = store$address$county,
      latitude = store$geolocation$latitude,
      longitude = store$geolocation$longitude,
      latLng    = store$geolocation$latLng
    )) |>
    list_rbind()
}

# just only check if above function worked 
county |> 
  filter(state == "OH", county_name == "HAMILTON") |> 
  pmap(stores)



# run for all counties
county_stores <- county |>
  pmap(possibly(stores, quiet = FALSE), .progress = TRUE) |>   # quiet = FALSE shows errors
  list_rbind() |>
  distinct(locationId, .keep_all = TRUE)


write_rds(county_stores, "raw/kroger/kroger_county_stores_raw.rds")



################################################################################
# Download Kroger retail Egg data
################################################################################

county_stores <- read_rds("raw/kroger/kroger_county_stores_raw.rds")


# Egg products at one store
get_eggs <- function(location_id, start = 0) {   # start = how many results to skip
  resp <- request("https://api.kroger.com/v1/products") |>
    req_url_query(filter.term       = "eggs",
                  filter.locationId = location_id,     # locations with kroger store
                  filter.limit      = 50,              # 50 products per page (the API maximum)
                  filter.start      = if(start > 0) start) |>           # if there are more than 50 egg products
    req_oauth_client_credentials(kroger_client, scope = "product.compact") |>
    req_user_agent("USER-EMAIL-ADDRESS") |>    # insert your email address that you used to set up kroger api
    req_throttle(rate = 2) |>
    req_perform() |>
    resp_body_json()
  
  products <- resp$data                                # return null if no eggs in store
  if (length(products) == 0) return(NULL)
  
  # NOTE: hoist() pulls one value out of each product's nested list;
  # list("items", 1, "price", "regular") means product$items[[1]]$price$regular.
  # Anything the API doesn't return becomes NA.
  
  
  tibble(product = products) |>
    hoist(product,
          productId  = "productId",
          upc        = "upc",
          brand      = "brand",
          category_3      = list("categories", 3),
          countryOrigin   = "countryOrigin",
          description     = "description",
          snapEligible    = "snapEligible",
          declaration_1   = list("manufacturerDeclarations", 1),
          declaration_2   = list("manufacturerDeclarations", 2),
          nonGmo          = "nonGmo",
          organicClaimName   = "organicClaimName",
          receiptDescription = "receiptDescription",
          price_regular   = list("items", 1, "price", "regular"),
          price_promo     = list("items", 1, "price", "promo"),  
          size            = list("items", 1, "size"),
          avg_rating      = list("items", 1, "ratingsAndReviews", "averageOverallRating"),
          n_reviews      = list("items", 1, "ratingsAndReviews", "totalReviewCount"),
          price_national = list("items", 1, "nationalPrice", "regular"),    # national price (pricing zones)
          promo_national = list("items", 1, "nationalPrice", "promo"),      
          stock_level    = list("items", 1, "inventory", "stockLevel"),     # HIGH / LOW / TEMPORARILY_OUT_OF_STOCK
          in_store       = list("items", 1, "fulfillment", "instore"),      # sold at this store
          aisle          = list("aisleLocations", 1, "description")) |>     
    select(-product) |>
    mutate(locationId = location_id, search_rank = start + row_number(), .before = 1)   # position of search; rank 51, 52, … on page 2
}

#  test one store to check if above function worked
get_eggs(county_stores$locationId[1])


# All stores (I checked all stores have shell eggs less than 100, so two step is enough)

# first step: 0-50
eggs_p1 <- county_stores$locationId |>
  map(possibly(get_eggs, quiet = FALSE), .progress = TRUE) |>
  list_rbind()

# second step: 50-100
eggs_p2 <- county_stores$locationId |>
  map(possibly(\(id) get_eggs(id, start = 50), quiet = FALSE), .progress = TRUE) |>
  list_rbind()

# Combine both
eggs_all <- bind_rows(eggs_p1, eggs_p2) |>
  distinct(locationId, productId, .keep_all = TRUE)    # remove duplicates in case a product appears on both pages


write_rds(eggs_all, "raw/kroger/kroger_eggs_raw.rds")


# clean the data

eggs_only <- eggs_all |>
  left_join(county_stores |> select(locationId, chain, state, county, city, zipCode, latLng),
            by = "locationId") |>                                   # add store location info
  filter(str_detect(description, regex("\\beggs?\\b", ignore_case = TRUE)),        # names containing the word egg or eggs
         !str_detect(description, regex("noodle|roll|nog|candy|chocolate", ignore_case = TRUE))) |>   # remove products with these descriptions
  mutate(cage_free = str_detect(description,             # TRUE if the name says cage-free, free-range, pasture-raised or organic
                                regex("cage[- ]?free|free[- ]range|pasture[- ]raised|organic", ignore_case = TRUE)))

# save file
write_csv(eggs_only, "clean/clean_kroger_eggs.csv")



################################################################################
           # Census Geocoder
################################################################################
# Purpose:
# To get census tract for each kroger stores 
# A tract is a small neighborhood, about 4,000 people. It is useful to join the  
# ACS data so that we can see income and education of residents

stores <- read_rds("raw/kroger/kroger_county_stores_raw.rds") |>  
  select(locationId, latitude, longitude) 


# function to get tract code and land area
geo_tract <- function(lat, lon) {
  tract <- request("https://geocoding.geo.census.gov/geocoder/geographies/coordinates") |>
    req_url_query(x = lon, y = lat,             
                  benchmark = "Public_AR_Current",    # current Census map
                  vintage = "ACS2024_Current",      # tract boundaries that match the ACS 2024 5-year
                  layers  = "Census Tracts",
                  format  = "json") |>
    req_throttle(rate = 2) |>                         # 2 requests per second
    req_perform() |>
    resp_body_json() |>
    pluck("result", "geographies", "Census Tracts", 1) 
  tibble(tract_geoid   = tract$GEOID    %||% NA_character_,   # %||% returns values on the left if left is not null, otherwise right one.
         tract_land_m2 = tract$AREALAND %||% NA_real_)        
}



# if the above function fails, return NA
safe_geo_tract <- possibly(geo_tract,
                           otherwise = tibble(tract_geoid = NA_character_, tract_land_m2 = NA_real_))

# Function to map geocode tract data with store data
geocode_stores <- function(stores) {
  tracts <- map2(stores$latitude, stores$longitude, safe_geo_tract, .progress = TRUE) |>
    list_rbind()  
  bind_cols(stores, tracts)
}

# Run the mapping 
store_tracts <- geocode_stores(stores)

# how many stores failed
sum(is.na(store_tracts$tract_geoid))

write_csv(store_tracts, "raw/census/store_tracts.csv")



################################################################################
# ACS data (2024 5-year, census-tract level)
################################################################################

acs_vars <- c(population = "B01003_001E", median_income = "B19013_001E", white = "B02001_002E", 
              black = "B02001_003E", asian = "B02001_005E", adults_over_25 = "B15003_001E", 
              bachelors = "B15003_022E", median_age = "B01002_001E", hh_size = "B25010_001E",  
              all_households    = "B22003_001E", hh_snap = "B22003_002E")


# Now we will download the data with this function
get_acs_tract <- function(state_fips) {
  raw <- request("https://api.census.gov/data/2024/acs/acs5") |>
    req_url_query(get   = paste(acs_vars, collapse = ","),   # B01003_001E,B19013_001E,...
                  `for` = "tract:*",
                  `in`  = paste0("state:", state_fips),   # for each state fips
                  key   = Sys.getenv("us_census_api")) |> 
    #req_retry(max_tries = 3) |>                              # if the request drops, try again
    req_perform() |>
    resp_body_json(simplifyVector = TRUE)                    # make it structured table
  as_tibble(raw[-1, , drop = FALSE], .name_repair = ~ raw[1, ])   # remove row 1 and use it as the column names
}


acs_tract <- store_tracts$tract_geoid |>
  str_sub(1, 2) |> 
  unique() |> 
  na.omit() |>               # first 2 digits = state FIPS; one per state with a store
  map(get_acs_tract, .progress = TRUE) |>          # download each state
  list_rbind() |>
  rename(all_of(acs_vars)) |>
  mutate(tract_geoid = paste0(state, county, tract),      # 11-digit tract code
         across(all_of(names(acs_vars)), \(x) as.numeric(x)),
         across(all_of(names(acs_vars)), \(x) if_else(x < 0, NA, x)))  # assign as NA for negatives (usually missing)


write_csv(acs_tract, "raw/census/acs_tract_2024.csv") 

store_acs <- left_join(store_tracts, acs_tract, by = "tract_geoid")   # attach tract data to each store


write_csv(store_acs, "clean/clean_store_tract_acs2024.csv")





################################################################################
# SNAP retailers
################################################################################

# These are stores that accept SNAP from USDA ARCGIS data This is intended to measure how 
# nearness impacts their competitiveness and will be used as control.
# I kept big stores.

snap_store <- function(offset) {
  request("https://services1.arcgis.com/RLQu0rK7h4kbsBq5/arcgis/rest/services/snap_retailer_location_data/FeatureServer/0/query") |>
    req_url_query(where = "Store_Type IN ('Supermarket','Super Store')",        # filter: Walmart/Costco/Sam's = Super Store; Aldi = Supermarket
                  outFields         = "*",          # all columns (name, address, type, lat/lon, ...)
                  returnGeometry    = "false",      # skip map shapes; lat/lon are already columns
                  orderByFields     = "ObjectId",   # fixed order, so pages don't overlap or skip rows
                  resultOffset      = offset,       # start at this row (0, 1000, 2000, ...)
                  resultRecordCount = 1000,         # rows per page (the map's maximum)
                  f                 = "json") |>
    req_perform() |>
    resp_body_json(simplifyVector = TRUE) |>
    pluck("features", "attributes") |> 
    as_tibble()
}

# Calculate the number of retailers
snap_n <- request("https://services1.arcgis.com/RLQu0rK7h4kbsBq5/arcgis/rest/services/snap_retailer_location_data/FeatureServer/0/query") |>
  req_url_query(where = "Store_Type IN ('Supermarket','Super Store')",  
                returnCountOnly = "true", f = "json") |>   # count only
  req_perform() |>
  resp_body_json() |>
  pluck("count")


# Download the data
snap <- seq(0, snap_n - 1, by = 1000) |>            # starting row of each page
  map(snap_store, .progress = TRUE) |>
  list_rbind() |> 
  clean_names() |>
  mutate(chain = case_when(     # TRUE = ignore upper/lower case; \\b...\\b = written distinctly with no pre or post letters
    str_detect(store_name, regex("wal[- ]?mart", TRUE))  ~ "walmart",     # Walmart, Wal-Mart, Wal Mart
    str_detect(store_name, regex("sam'?s club", TRUE))   ~ "sams_club",
    str_detect(store_name, regex("\\bcostco\\b", TRUE))  ~ "costco",
    str_detect(store_name, regex("\\baldi\\b", TRUE))    ~ "aldi",
    str_detect(store_name, regex("\\btarget\\b", TRUE))  ~ "target",
    str_detect(store_name, regex("kroger|ralphs|fred meyer|king soopers|smith'?s food|fry'?s|qfc|dillons|food ?4 ?less|harris teeter|mariano'?s|pick ?'?n ?save", TRUE)) ~ "kroger_family",   # Kroger's stores
    .default = "other"))  # the rest


# Number of stores
count(snap, chain)

write_csv(snap, "raw/usda/snap_retailers.csv")



################################################################################
# Bureau of Economic Analysis: Regional Price Parities
################################################################################

# Purpose:
# The BEA state price parity will be useful as control in the analysis.


# BEA Regional Price Parities: SARPP = states)

request("https://apps.bea.gov/regional/zip/SARPP.zip") |>         # states
  req_perform(path = "raw/bea/SARPP.zip")

unzip("raw/bea/SARPP.zip", exdir = "raw/bea")   # SARPP_STATE_2008_2024.csv

# clean each file
read_rpp <- function(file) {
  read_csv(file, col_types = cols(.default = "c")) |>    # read as character
    filter(!is.na(LineCode)) |>       # drop note lines (they have NA values in LineCode)
    select(GeoFIPS, GeoName, LineCode, `2008`:`2024`) |> 
    pivot_longer(`2008`:`2024`, names_to = "year", values_to = "rpp") |>   
    mutate(GeoFIPS = str_trim(GeoFIPS),
           GeoName = str_remove(GeoName, " \\*$"),
           year    = as.integer(year),
           rpp     = parse_number(rpp, na = c("(NA)", "(D)")),    # assign (NA) and (D) as NA
           item    = recode(LineCode, "1" = "rpp_all", "2" = "rpp_goods", "3" = "rpp_housing",
                            "4" = "rpp_utilities", "5" = "rpp_other")) |>
    select(-LineCode) |>
    pivot_wider(names_from = item, values_from = rpp)
}


# among files in the folder, based on above function, it reads and cleans the csvs 
# with names starting with SARPP_STATE

rpp_state <- read_rpp(list.files("raw/bea", "^SARPP_STATE", full.names = TRUE))

write_csv(rpp_state, "clean/clean_rpp_state.csv")




################################################################################
# Highly pathogenic Avian Influenza
################################################################################

# Purpose:
# The goal of this is to incorporate how Avian diseases have affected prices of eggs.


# to obtain the url for dynamic scraping
data_url <- request("https://www.aphis.usda.gov/livestock-poultry-disease/avian/avian-influenza/hpai-detections/commercial-backyard-flocks") |>
  req_user_agent("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/154.0.0.0 Safari/537.36") |>
  req_verbose() |>
  req_perform()
Sys.sleep(5)


url <- resp_body_html(data_url) |>
  html_element("iframe.iframe-embed__iframe") |>
  html_attr("src")
Sys.sleep(5)

new_url <- url |>
  str_remove("[?].*$") |>     # drop everything after "?"
  str_remove("/[^/]+$")       # drop the last piece (dashboard name)

new_url

csv_url <- paste0(new_url, "/ExportToCsv.csv")

avian_raw <- read_csv(csv_url, col_types = cols(.default = col_character()))

write_csv(avian_raw, "raw/usda/avian_flu_outbreak.csv")

avian <- avian_raw |>
  transmute(confirmed      = ymd(as.character(`Confirmed Diagnosis`)),
            state          = State,
            county         = `County Name`,
            production     = Production,
            special_id     = `Special ID`,
            birds_affected = parse_number(as.character(`Birds Affected (Table)`)))   # "1,046,900" -> 1046900

write_csv(avian, "clean/avian_flu_outbreak.csv")

################################################################################
# Wild bird flu detections (APHIS)
################################################################################

# tell chrome to save the file in desired folder
dir <- normalizePath("raw/usda", mustWork = FALSE)

# start session for dynamic scraping

session <- selenider_session(
  browser = "chrome",
  options = chromote_options(headless = F),   # see result
  session = "chromote",
  timeout = 10)
Sys.sleep(5)

# prevent breaking while scraping
session$driver$Network$setUserAgentOverride(
  userAgent = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/154.0.0.0 Safari/537.36")


# resize the screen for smooth interaction
session$driver$Emulation$setDeviceMetricsOverride(
  width = 1400, height = 900, deviceScaleFactor = 1, mobile = FALSE,
  screenWidth = 1920, screenHeight = 1080)

# Tell Chrome to save downloads into dir
session$driver$Browser$setDownloadBehavior(
  behavior = "allow", downloadPath = dir)

open_url("https://www.aphis.usda.gov/livestock-poultry-disease/avian/avian-influenza/hpai-detections/wild-birds")
Sys.sleep(5)


# download the csv
session |>
  find_element("button.dt-button.buttons-csv.buttons-html5.c-button") |>
  elem_click()
Sys.sleep(5)


# then: clean the data
wild <- read_csv("raw/usda/hpai-wild-birds.csv", col_types = cols(.default = "c")) |>
  clean_names() |>                 
  mutate(across(contains("date"), \(x) as_date(parse_date_time(x, "mdy")))) # read data either as mdy


write_csv(wild, "clean/hpai_wild_birds_clean.csv")


################################################################################
# Download US states shape files
################################################################################

session <- selenider_session(
  browser = "chrome",
  options = chromote_options(headless = F),   # see result
  session = "chromote",
  timeout = 10)
Sys.sleep(5)

# prevent breaking while scraping
session$driver$Network$setUserAgentOverride(
  userAgent = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/154.0.0.0 Safari/537.36")


open_url("https://www.census.gov/en.html")
Sys.sleep(5)


# click menu
session |>
  find_element("i.o-menu-1") |>
  elem_click()
Sys.sleep(5)

# click data and maps
session |>
  find_elements("div.uscb-header-panel-mainnav-item-label") |>
  elem_find(has_text("Data & Maps")) |>
  elem_click()
Sys.sleep(5)

# click mapping files
session |>
  find_elements("a.uscb-header-panel-content-link") |>
  elem_find(has_text("Mapping Files")) |>
  elem_click()
Sys.sleep(5)

# select 2025
session |>
  find_element("#text-list-165fd3a041_tabs > div.uscb-layout-row.uscb-hide-md > li:nth-child(5)") |>
  elem_click()
Sys.sleep(5)

# click cartographic boundary files
session |>
  find_element("#text-list-165fd3a041 > ul.cmp-list.uscb-grid-wrap-container.uscb-layout-row.uscb-wrap > li:nth-child(2) > a > div.cmp-list__item-title.uscb-heading-2") |>
  elem_click()
Sys.sleep(5)

# extract the href link
file_url <- session |>
  find_element("body > div.uscb-main-container > div > div > div.responsivegrid.uscb-main-responsivegrid.uscb-grid-6.uscb-grid-tbl-12.uscb-grid-mbl-4.uscb-grid-offset-L-tbl-0.aem-GridColumn--tablet--12.aem-GridColumn--offset--tablet--0.aem-GridColumn--default--none.aem-GridColumn--phone--none.aem-GridColumn--phone--12.aem-GridColumn--tablet--none.aem-GridColumn.aem-GridColumn--default--7.aem-GridColumn--offset--phone--0.aem-GridColumn--offset--default--0 > div > div.pagetab.tab.aem-GridColumn--tablet--12.aem-GridColumn--phone--12.aem-GridColumn.aem-GridColumn--default--7 > div.uscb-tab-list > div > div:nth-child(70) > div > section > div > p:nth-child(4) > a:nth-child(1)") |>
  elem_attr("href")


# Download directly into the folder
download.file(file_url, destfile = "raw/shapes/states/cb_2025_us_state_20m.zip", mode = "wb")
unzip("raw/shapes/states/cb_2025_us_state_20m.zip", exdir = "raw/shapes/states")   # unzip the folder




################################################################################
# Survey of egg supply and production price
################################################################################
session <- selenider_session(
  browser = "chrome",
  options = chromote_options(headless = F),   # see result
  session = "chromote",
  timeout = 10)

# report a desktop screen so Quick Stats doesn't redirect to /mobile
session$driver$Emulation$setDeviceMetricsOverride(
  width = 1400, height = 900, deviceScaleFactor = 1, mobile = FALSE,
  screenWidth = 1920, screenHeight = 1080)
Sys.sleep(2)


# prevents error while scraping
session$driver$Network$setUserAgentOverride(
  userAgent = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/154.0.0.0 Safari/537.36")


open_url("https://www.nass.usda.gov/Surveys/Guide_to_NASS_Surveys/Chickens_and_Eggs/index.php")
Sys.sleep(2)

# click quick stat 2
session |>
  find_element("#data > ul > li:nth-child(1) > a") |>
  elem_click()
Sys.sleep(10)

session |>
  find_element("#source_desc > option:nth-child(2)") |>
  elem_click()
Sys.sleep(10)

session |>
  find_element("#sector_desc > option:nth-child(1)") |>
  elem_click()
Sys.sleep(10)

session |>
  find_element("#group_desc > option:nth-child(5)") |>
  elem_click()
Sys.sleep(10)

session |>
  find_element("#commodity_desc > option:nth-child(3)") |>
  elem_click()
Sys.sleep(10)

session |>
  find_element("#statisticcat_desc > option:nth-child(9)") |>
  elem_click()
Sys.sleep(10)

session |>
  find_element("#short_desc > option:nth-child(2)") |>
  elem_click()
Sys.sleep(10)

session |>
  find_element("#agg_level_desc > option:nth-child(3)") |>
  elem_click()
Sys.sleep(10)

s("#year") |> 
  elem_select(index = c(1, 2, 3))
Sys.sleep(10)

session |>
  find_element("#freq_desc > option:nth-child(2)") |>
  elem_click()
Sys.sleep(10)

session |>
  find_element("#submit001_label") |>
  elem_click()
Sys.sleep(10)

session |>
  find_element("#rowCount2 > a:nth-child(3)") |>
  elem_click()

url <- current_url()

egg_survey_raw <- read_html(url) |>
  html_table() |>
  list_rbind()

egg_survey_raw <- egg_survey_raw |>
  select(year = Year, month = Period, state = State, state_ansi = `State ANSI`,
         data_item = `Data Item`, value = Value)

write_csv(egg_survey_raw, "raw/usda/usda_egg_production.csv")
