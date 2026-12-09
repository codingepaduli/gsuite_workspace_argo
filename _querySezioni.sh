#!/bin/bash

source "./_environment.sh"
source "./_environment_working_tables.sh"
source "./_maps.sh"

FLAG_ON=0
FLAG_OFF=1

function query::dropTableIfExists() {
  echo "
    DROP TABLE IF EXISTS '$TABELLA_SEZIONI';
  "
}

function query::createTableIfNotExists() {
  echo "
    CREATE TABLE IF NOT EXISTS '$TABELLA_SEZIONI' (
      cl INTEGER NOT NULL,
      letter TEXT NOT NULL,
      addr_argo TEXT NOT NULL,
      sez_argo TEXT NOT NULL,
      addr_gsuite TEXT NOT NULL,
      sez_gsuite TEXT NOT NULL,
      sezione_gsuite TEXT NOT NULL,
      email_coordinatore TEXT DEFAULT NULL
    ) STRICT
  "
}

function query::defaultSectionParam() {
  local -A sectionParam=()
  sectionParam[FIELDS]=" cl,letter,addr_argo,sez_argo,addr_gsuite,sez_gsuite,sezione_gsuite,email_coordinatore "
  sectionParam[ORDERING]=" sezione_gsuite "
  sectionParam[FLAG_YEARS]="$FLAG_ON"
  sectionParam[FILTER_YEARS]="$SQL_FILTRO_ANNI"
  sectionParam[FLAG_ADDRESS_ARGO]="$FLAG_ON"
  sectionParam[FILTER_ADDRESS_ARGO]="$SQL_FILTRO_SEZIONI"
  sectionParam[FLAG_ADDRESS_GSUITE]="$FLAG_OFF"
  sectionParam[FILTER_ADDRESS_GSUITE]=" '' "
  sectionParam[FLAG_CLASSES]="$FLAG_OFF"
  sectionParam[FILTER_CLASSES]=" '' "
  sectionParam[FLAG_SUPERVISORS_EXISTS]="$FLAG_OFF"
  sectionParam[FLAG_SUPERVISORS_NOT_EXISTS]="$FLAG_OFF"

  declare -p "sectionParam"
}

function query::getQuerySezioni {
  local queryParam
  queryParam="${1}"

  # clona mappa
  local -A sectionParam=()
  eval "${queryParam}"
  
  echo "
    SELECT ${sectionParam[FIELDS]}
    FROM $TABELLA_SEZIONI
    WHERE 1=1 
      AND (1=${sectionParam[FLAG_YEARS]} OR 
        cl IN ( ${sectionParam[FILTER_YEARS]} ) )
      AND (1=${sectionParam[FLAG_ADDRESS_ARGO]} OR 
        addr_argo IN ( ${sectionParam[FILTER_ADDRESS_ARGO]} ) )
      AND (1=${sectionParam[FLAG_ADDRESS_GSUITE]} OR 
        addr_gsuite IN ( ${sectionParam[FILTER_ADDRESS_GSUITE]} ) )
      AND (1=${sectionParam[FLAG_CLASSES]} OR 
        sezione_gsuite IN ( ${sectionParam[FILTER_CLASSES]} ) )
      AND (1=${sectionParam[FLAG_SUPERVISORS_EXISTS]} OR 
        ( email_coordinatore IS NOT NULL AND LOWER( email_coordinatore) != '' ) )
      AND (1=${sectionParam[FLAG_SUPERVISORS_NOT_EXISTS]} OR 
        ( email_coordinatore IS NULL OR LOWER(email_coordinatore) = '' ) )
    ORDER BY ${sectionParam[ORDERING]} ASC;
  " 
}

function query::querySezioniTutte {
  local queryParam
  queryParam="$(query::defaultSectionParam)"

  # clona mappa
  local -A sectionParam=()
  eval "$queryParam"

  # modifica mappa
  sectionParam[FIELDS]="${1:-${sectionParam[FIELDS]}}"
  sectionParam[ORDERING]="${2:-${sectionParam[ORDERING]}}"

  # clona mappa modificata
  local queryParamString
  queryParamString="$(declare -p sectionParam)"

  local query
  query="$(query::getQuerySezioni "$queryParamString")"
  echo "$query"
}

function query::querySezioniSupervisorNotEmpty {
  local queryParam
  queryParam="$(query::defaultSectionParam)"

  # clona mappa
  local -A sectionParam=()
  eval "$queryParam"

  # modifica mappa
  sectionParam[FIELDS]="${1:-${sectionParam[FIELDS]}}"
  sectionParam[ORDERING]="${2:-${sectionParam[ORDERING]}}"
  sectionParam[FLAG_SUPERVISORS_EXISTS]="$FLAG_ON"

  # clona mappa modificata
  local queryParamString
  queryParamString="$(declare -p sectionParam)"

  local query
  query="$(query::getQuerySezioni "$queryParamString" )"
  echo "$query"
}

function query::queryCreaSezioniDaStudenti {
  local query="
    SELECT cl, sez_argo, letter, addr_argo, 
      UPPER(addr_gsuite) AS addr_gsuite, 
      UPPER(letter || '_' || addr_gsuite) AS sez_gsuite,
      UPPER(cl || letter || '_' || addr_gsuite) AS sezione_gsuite
    FROM (
      SELECT DISTINCT 
        LOWER(TRIM(sa.cl)) AS cl,
        LOWER(TRIM(sa.sez)) AS sez_argo,
        UPPER(TRIM(SUBSTR(sa.sez,1,1))) AS letter,
        LOWER(TRIM(SUBSTR(sa.sez,2))) AS addr_argo,
        CASE
          WHEN LOWER(TRIM(SUBSTR(sa.sez,2))) = 'in' THEN 'INF' 
          WHEN LOWER(TRIM(SUBSTR(sa.sez,2))) = 'm' THEN 'MEC' 
          WHEN LOWER(TRIM(SUBSTR(sa.sez,2))) = 'mdd' THEN 'MDD' 
          WHEN LOWER(TRIM(SUBSTR(sa.sez,2))) = 'me_sirio' THEN 'MEC_SIRIO'
          WHEN LOWER(TRIM(SUBSTR(sa.sez,2))) = 'm_sirio' THEN 'MEC_SIRIO' 
          WHEN LOWER(TRIM(SUBSTR(sa.sez,2))) = 'tlt' THEN 'TLC' 
          WHEN LOWER(TRIM(SUBSTR(sa.sez,2))) = 'tr' THEN 'AER' 
          ELSE LOWER(TRIM(SUBSTR(sa.sez,2)))
        END AS addr_gsuite
      FROM $TABELLA_STUDENTI sa 
      ORDER BY sa.cl, sa.sez
    )
  "
  echo "$query"
}

# Esempio di come chiamare la funzione
function execDebug {
  if log::level_is_active "DEBUG"; then
    local param
    param="$(query::defaultSectionParam)"
    echo "$param"
    
    local query
    query="$(query::querySezioniSupervisorNotEmpty)"
    echo "$query"
  fi
}

execDebug
