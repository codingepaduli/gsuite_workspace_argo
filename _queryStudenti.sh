#!/bin/bash

source "./_environment.sh"
source "./_environment_working_tables.sh"
source "./_maps.sh"

FLAG_ON=0
FLAG_OFF=1

function query::dropTableIfExists() {
  local TABLE="${1:-${TABELLA_STUDENTI}}"
  echo "
    DROP TABLE IF EXISTS '$TABLE';
  "
}

function query::createTableIfNotExists() {
  local TABLE="${1:-${TABELLA_STUDENTI}}"
  echo "
    CREATE TABLE IF NOT EXISTS '$TABLE' ( 
      cognome TEXT NOT NULL, 
      nome TEXT NOT NULL, 
      cod_fisc TEXT NOT NULL, 
      cl INTEGER NOT NULL, 
      sez TEXT NOT NULL, 
      e_mail TEXT,
      email_pa TEXT,
      email_ma TEXT,
      email_gen TEXT,
      matricola INTEGER,
      codicesidi TEXT,
      datan TEXT,                       -- DATE
      ritira TEXT,
      datar TEXT,                       -- DATE
      email_gsuite TEXT DEFAULT NULL,
      aggiunto_il TEXT DEFAULT NULL,
      CHECK (
        ( 
          length(datan)=10
          AND SUBSTR(datan,1,2) GLOB '[0-9][0-9]'
          AND SUBSTR(datan,3,1)='/'
          AND SUBSTR(datan,4,2) GLOB '[0-9][0-9]'
          AND SUBSTR(datan,6,1)='/'
          AND SUBSTR(datan,7,4) GLOB '[0-9][0-9][0-9][0-9]'
        ) OR (
          length(datan)=10
          AND SUBSTR(datan,1,4) GLOB '[0-9][0-9][0-9][0-9]'
          AND SUBSTR(datan,5,1)='-'
          AND SUBSTR(datan,6,2) GLOB '[0-9][0-9]'
          AND SUBSTR(datan,8,1)='-'
          AND SUBSTR(datan,9,2) GLOB '[0-9][0-9]'
        )
      ),
      CHECK (
        datar IS NULL
        OR TRIM(datar) = ''
        OR (
          length(datar)=10
          AND SUBSTR(datar,1,2) GLOB '[0-9][0-9]'
          AND SUBSTR(datar,3,1)='/'
          AND SUBSTR(datar,4,2) GLOB '[0-9][0-9]'
          AND SUBSTR(datar,6,1)='/'
          AND SUBSTR(datar,7,4) GLOB '[0-9][0-9][0-9][0-9]'
        ) OR (
          length(datar)=10
          AND SUBSTR(datar,1,4) GLOB '[0-9][0-9][0-9][0-9]'
          AND SUBSTR(datar,5,1)='-'
          AND SUBSTR(datar,6,2) GLOB '[0-9][0-9]'
          AND SUBSTR(datar,8,1)='-'
          AND SUBSTR(datar,9,2) GLOB '[0-9][0-9]'
        )
      )
    ) STRICT;
  "
}

function query:checkWrongDate() {
  local TABLE="${1:-${TABELLA_STUDENTI}}"

  echo "
    SELECT rowid, cod_fisc, cognome, nome, datan, datar
    FROM $TABLE
    WHERE (
        datan IS NULL OR TRIM(datan) = '' OR
        (
          datan GLOB '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]' AND
          date(SUBSTR(datan,7,4) || '-' || SUBSTR(datan,4,2) || '-' || SUBSTR(datan,1,2)) IS NULL
        )
      ) OR (
        datar IS NOT NULL AND
        datar GLOB '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]' AND
        date(SUBSTR(datar,7,4) || '-' || SUBSTR(datar,4,2) || '-' || SUBSTR(datar,1,2)) IS NULL
      )
    ;
  "
}

function query::normalizeFields() {
  local TABLE="${1:-${TABELLA_STUDENTI}}"
  
  echo "
    UPDATE $TABLE 
    SET cod_fisc = TRIM(UPPER(cod_fisc)),
      email_gsuite = TRIM(LOWER(email_gsuite)),
      cognome = TRIM(UPPER(cognome)),
      nome = TRIM(UPPER(nome)),
      sez = TRIM(sez);
  "
}

function query::normalizeBirthDate() {
  local TABLE="${1:-${TABELLA_STUDENTI}}"
  
  echo "
    UPDATE $TABLE 
    SET datan = SUBSTR(datan, 7, 4) || '-'
        || SUBSTR(datan, 4, 2) || '-' || SUBSTR(datan, 1, 2);
  "
}

# converte 13/06/2011 in 2011-06-13
function query::normalizeRetiredDate() {
  local TABLE="${1:-${TABELLA_STUDENTI}}"
  echo "
    UPDATE $TABLE 
    SET datar = SUBSTR(datar, 7, 4) || '-'
      || SUBSTR(datar, 4, 2) || '-' || SUBSTR(datar, 1, 2)
    WHERE datar IS NOT NULL AND TRIM(datar) != '';
  "
}

function query::normalizeEmailGSuite() {
  local TABLE="${1:-${TABELLA_STUDENTI}}"
  echo "
    UPDATE $TABLE 
    SET email_gsuite=''
    WHERE email_gsuite IS NULL OR TRIM(email_gsuite) = '';
  "
}

function query::normalizeInsertDate() {
  local TABLE="${1:-${TABELLA_STUDENTI}}"
  echo "
    UPDATE $TABLE 
    SET aggiunto_il=''
    WHERE aggiunto_il IS NULL OR TRIM(aggiunto_il) = '';
  "
}

function query::normalizeSirioSection() {
  echo "
    UPDATE $TABELLA_STUDENTI_SERALE 
    SET sez = TRIM(sez) || '_sirio';
  "
}

function query::showUsername() {
  local TABLE="${1:-${TABELLA_STUDENTI}}"
  echo "
    WITH
      utentiPrimoNome AS (
        -- seleziono solo il primo nome, separando al primo spazio trovato
        SELECT *, CASE 
                    WHEN INSTR(nome,' ')=0 THEN nome 
                    ELSE SUBSTR(nome,1,INSTR(nome,' ')-1) 
                  END AS primonome 
        FROM $TABLE
      ),
      campiUtenteNormalizzati AS (
        -- normalizzo i campi in lowercase togliendo apostrofi e spazi 
        SELECT *,
          REPLACE(REPLACE(LOWER(cognome), '''',''), ' ', '') AS cognome_norm,
          REPLACE(REPLACE(LOWER(nome), '''', ''), ' ', '') AS nome_norm,
          REPLACE(REPLACE(LOWER(primonome), '''', ''), ' ', '') AS primonome_norm
        FROM utentiPrimoNome
      ),
      utentiConUsername AS (
        -- compongo lo username
        SELECT *, 
          CASE
            WHEN cl = 1 THEN 's.' || cognome_norm || '.' || primonome_norm || '.' || matricola || '@$DOMAIN'
            WHEN cl = 2 THEN 's.' || cognome_norm || '.' || primonome_norm || '.' || matricola || '@$DOMAIN'
            WHEN cl = 3 THEN 's.' || cognome_norm || '.' || primonome_norm || '.' || matricola || '@$DOMAIN'
            WHEN cl = 4 THEN 's.' || cognome_norm || '.' || primonome_norm || '@$DOMAIN'
            ELSE 's.' || primonome_norm || '.' || cognome_norm || '@$DOMAIN'
          END AS usernameDiurno, 
            's.' || cognome_norm || '.' || primonome_norm || '.' || matricola 
            || '@$DOMAIN' AS usernameSerale
        FROM campiUtenteNormalizzati
      )
    SELECT *
    FROM utentiConUsername
  "
}

function query::creaUsernameDiurno() {
  local TABLE="${1:-${TABELLA_STUDENTI}}"

  local utentiConUsername
  utentiConUsername="$(query::showUsername "$TABLE")"

  echo "
    UPDATE $TABLE 
    SET email_gsuite = ucu.usernameDiurno,
        aggiunto_il = '$CURRENT_DATE'
    FROM 
      ( $utentiConUsername ) AS ucu
    WHERE ($TABLE.cod_fisc = ucu.cod_fisc)
      AND ($TABLE.sez NOT LIKE '%_sirio')
      AND ($TABLE.email_gsuite is NULL OR TRIM($TABLE.email_gsuite) = '') 
      AND ($TABLE.matricola IS NOT NULL AND TRIM($TABLE.matricola) != '')
      AND ($TABLE.datar IS NULL OR TRIM($TABLE.datar) = '');
  "
}

function query::creaUsernameSerale() {
  local TABLE="${1:-${TABELLA_STUDENTI}}"

  local utentiConUsername
  utentiConUsername="$(query::showUsername "$TABLE")"

  echo "
    UPDATE $TABLE 
    SET email_gsuite = ucu.usernameSerale,
        aggiunto_il = '$CURRENT_DATE'
    FROM 
      ( $utentiConUsername ) AS ucu
    WHERE ($TABLE.cod_fisc = ucu.cod_fisc)
      AND ($TABLE.sez LIKE '%_sirio')
      AND ($TABLE.email_gsuite is NULL OR TRIM($TABLE.email_gsuite) = '') 
      AND ($TABLE.matricola IS NOT NULL AND TRIM($TABLE.matricola) != '')
      AND ($TABLE.datar IS NULL OR TRIM($TABLE.datar) = '');
  "
}

# Unused
# function query::createEmailDiurno() {
#   local TABLE="${1:-${TABELLA_STUDENTI}}"
#   echo "
#     UPDATE $TABLE 
#     SET email_gsuite = 
#     CASE
#       WHEN cl = 1 THEN 's.' 
#       || REPLACE(REPLACE(cognome, '''',''), ' ', '') 
#       || '.' || REPLACE(REPLACE(nome, '''', ''), ' ', '') 
#       || '.' || matricola || '@$DOMAIN'
#       WHEN cl = 2 THEN 's.' 
#       || REPLACE(REPLACE(cognome, '''',''), ' ', '') 
#       || '.' || REPLACE(REPLACE(nome, '''', ''), ' ', '') 
#       || '.' || matricola || '@$DOMAIN'
#       WHEN cl = 3 THEN 's.' 
#       || REPLACE(REPLACE(cognome, '''',''), ' ', '') 
#       || '.' || REPLACE(REPLACE(nome, '''', ''), ' ', '') 
#       || '@$DOMAIN'
#       ELSE 's.' 
#       || REPLACE(REPLACE(nome, '''',''), ' ', '') 
#       || '.' || REPLACE(REPLACE(cognome, '''', ''), ' ', '') 
#       || '@$DOMAIN'
#     END,
#         aggiunto_il = '$CURRENT_DATE'
#     WHERE sez NOT LIKE '%_sirio' 
#         AND (email_gsuite is NULL OR TRIM(email_gsuite) = '') 
#         AND (matricola IS NOT NULL AND TRIM(matricola) != '')
#         AND (datar IS NULL OR TRIM(datar) = '');
#   "
# }

# Unused
# function query::createEmailSirio() {
#   local TABLE="${1:-${TABELLA_STUDENTI}}"
#   echo "
#     UPDATE $TABLE
#     SET email_gsuite = 's.' 
#         || REPLACE(REPLACE(cognome, '''',''), ' ', '') 
#         || '.' || REPLACE(REPLACE(nome, '''', ''), ' ', '') 
#         || '.' || matricola || '@$DOMAIN',
#       aggiunto_il = '$CURRENT_DATE'
#     WHERE sez LIKE '%_sirio' 
#         AND (email_gsuite is NULL OR TRIM(email_gsuite) = '')
#         AND (matricola IS NOT NULL AND TRIM(matricola) != '')
#         AND (datar IS NULL OR TRIM(datar) = '');
#   "
# }

function query::defaultStudentsParam() {
  local -A studentsParam=()
  studentsParam[FIELDS]=" cognome,nome,cod_fisc,st.cl,st.sez,e_mail,email_pa,email_ma,email_gen,matricola,codicesidi,datan,ritira,datar,email_gsuite,aggiunto_il"
  studentsParam[ORDERING]=" UPPER(cod_fisc) "
  studentsParam[TABLE]=" $TABELLA_STUDENTI "

  studentsParam[FLAG_COD_FISC_EXISTS]="$FLAG_OFF"
  studentsParam[FLAG_COD_FISC_NOT_EXISTS]="$FLAG_OFF"
  studentsParam[FLAG_COD_FISC_IN]="$FLAG_OFF"
  studentsParam[FILTER_COD_FISC_IN]=" '' "

  studentsParam[FLAG_MATRICOLA_EXISTS]="$FLAG_OFF"
  studentsParam[FLAG_MATRICOLA_NOT_EXISTS]="$FLAG_OFF"
  studentsParam[FLAG_CODICE_SIDI_EXISTS]="$FLAG_OFF"
  studentsParam[FLAG_CODICE_SIDI_NOT_EXISTS]="$FLAG_OFF"
  
  studentsParam[FLAG_DATA_RITIRO_IL]="$FLAG_OFF"
  studentsParam[FILTER_DATA_RITIRO_IL_MIN]=" '$PERIODO_STUDENTI_DA' "
  studentsParam[FILTER_DATA_RITIRO_IL_MAX]=" '$PERIODO_STUDENTI_A' "

  studentsParam[FLAG_AGGIUNTO_IL]="$FLAG_OFF"
  studentsParam[FILTER_AGGIUNTO_IL_MIN]=" '$PERIODO_STUDENTI_DA' "
  studentsParam[FILTER_AGGIUNTO_IL_MAX]=" '$PERIODO_STUDENTI_A' "

  studentsParam[FLAG_NON_CANCELLATO]="$FLAG_OFF"
  studentsParam[FLAG_CANCELLATO_IL]="$FLAG_OFF"
  studentsParam[FILTER_CANCELLATO_IL_MIN]=" '$PERIODO_STUDENTI_DA' "
  studentsParam[FILTER_CANCELLATO_IL_MAX]=" '$PERIODO_STUDENTI_A' "

  studentsParam[FLAG_EMAIL_GSUITE_EXISTS]="$FLAG_OFF"
  studentsParam[FLAG_EMAIL_GSUITE_NOT_EXISTS]="$FLAG_OFF"
  studentsParam[FLAG_EMAIL_GSUITE_IN]="$FLAG_OFF"
  studentsParam[FILTER_EMAIL_GSUITE_IN]=" '' "

  studentsParam[FLAG_EMAIL_GSUITE_PREFIX_IN]="$FLAG_OFF"
  studentsParam[FILTER_EMAIL_GSUITE_PREFIX_IN]=" '' "

  # Param sections
  studentsParam[FLAG_YEARS_IN]="$FLAG_ON"
  studentsParam[FILTER_YEARS_IN]="$SQL_FILTRO_ANNI"
  studentsParam[FLAG_ADDRESS_ARGO_IN]="$FLAG_ON"
  studentsParam[FILTER_ADDRESS_ARGO_IN]="$SQL_FILTRO_SEZIONI"
  studentsParam[FLAG_ADDRESS_GSUITE_IN]="$FLAG_OFF"
  studentsParam[FILTER_ADDRESS_GSUITE_IN]=" '' "
  studentsParam[FLAG_CLASSES_IN]="$FLAG_OFF"
  studentsParam[FILTER_CLASSES_IN]=" '' "
  studentsParam[FLAG_CLASSES_LIKE]="$FLAG_OFF"
  studentsParam[FILTER_CLASSES_LIKE]=" "
  studentsParam[FLAG_CLASSES_NOT_LIKE]="$FLAG_OFF"
  studentsParam[FILTER_CLASSES_NOT_LIKE]=" "
  studentsParam[FLAG_SUPERVISORS_EXISTS]="$FLAG_OFF"
  studentsParam[FLAG_SUPERVISORS_NOT_EXISTS]="$FLAG_OFF"

  declare -p "studentsParam"
}

function query::getQueryStudenti {
  local queryParam
  queryParam="${1}"

  # clona mappa
  local -A studentsParam=()
  eval "${queryParam}"
  
  echo "
    SELECT ${studentsParam[FIELDS]}
    FROM ${studentsParam[TABLE]} st 
      LEFT JOIN $TABELLA_SEZIONI sz  -- LEFT JOIN perchè quando copio gli studenti del serale nel diurno, le sezioni potrebbero non essere state ancora create
      ON LOWER(st.sez) = LOWER(sz.sez_argo) AND st.cl =sz.cl 
    WHERE 1=1 
      AND (1=${studentsParam[FLAG_COD_FISC_EXISTS]} OR 
        ( cod_fisc IS NOT NULL AND LOWER(cod_fisc) != '' ) )
      AND (1=${studentsParam[FLAG_COD_FISC_NOT_EXISTS]} OR 
        ( cod_fisc IS NULL OR LOWER(cod_fisc) = '' ) )
      AND (1=${studentsParam[FLAG_COD_FISC_IN]} OR 
        UPPER(cod_fisc) IN ( ${studentsParam[FILTER_COD_FISC_IN]} ) )
      AND (1=${studentsParam[FLAG_MATRICOLA_EXISTS]} OR 
        ( matricola IS NOT NULL AND LOWER(matricola) != '' ) )
      AND (1=${studentsParam[FLAG_MATRICOLA_NOT_EXISTS]} OR 
        ( matricola IS NULL OR LOWER(matricola) = '' ) )
      AND (1=${studentsParam[FLAG_CODICE_SIDI_EXISTS]} OR 
        ( codicesidi IS NOT NULL AND LOWER(codicesidi) != '' ) )
      AND (1=${studentsParam[FLAG_CODICE_SIDI_NOT_EXISTS]} OR 
        ( codicesidi IS NULL OR LOWER(codicesidi) = '' ) )
      AND (1=${studentsParam[FLAG_EMAIL_GSUITE_EXISTS]} OR 
        ( email_gsuite IS NOT NULL AND LOWER(email_gsuite) != '' ) )
      AND (1=${studentsParam[FLAG_EMAIL_GSUITE_NOT_EXISTS]} OR 
        ( email_gsuite IS NULL OR LOWER(email_gsuite) = '' ) )
      AND (1=${studentsParam[FLAG_EMAIL_GSUITE_IN]} OR 
        LOWER(email_gsuite) IN ( ${studentsParam[FILTER_EMAIL_GSUITE_IN]} ) )
      AND (1=${studentsParam[FLAG_EMAIL_GSUITE_PREFIX_IN]} OR 
        LOWER(SUBSTR(email_gsuite, 1, MIN(2, LENGTH(email_gsuite)))) 
          IN ( ${studentsParam[FILTER_EMAIL_GSUITE_PREFIX_IN]} ))
      AND (1=${studentsParam[FLAG_AGGIUNTO_IL]} OR 
        (aggiunto_il BETWEEN ${studentsParam[FILTER_AGGIUNTO_IL_MIN]} AND 
          ${studentsParam[FILTER_AGGIUNTO_IL_MAX]} ))
      AND (1=${studentsParam[FLAG_NON_CANCELLATO]} OR 
        (datar IS NULL OR LOWER(datar) = '' ))
      AND (1=${studentsParam[FLAG_CANCELLATO_IL]} OR 
        (datar IS NOT NULL AND LOWER(datar) != '' AND
        datar BETWEEN ${studentsParam[FILTER_CANCELLATO_IL_MIN]} AND
          ${studentsParam[FILTER_CANCELLATO_IL_MAX]} ))
      AND (1=${studentsParam[FLAG_YEARS_IN]} OR 
        st.cl IN ( ${studentsParam[FILTER_YEARS_IN]} ) )
      -- filtro sezioni
      AND (1=${studentsParam[FLAG_ADDRESS_ARGO_IN]} OR 
        LOWER(sz.addr_argo) IN ( ${studentsParam[FILTER_ADDRESS_ARGO_IN]} ) )
      AND (1=${studentsParam[FLAG_ADDRESS_GSUITE_IN]} OR 
        sz.addr_gsuite IN ( ${studentsParam[FILTER_ADDRESS_GSUITE_IN]} ) )
      AND (1=${studentsParam[FLAG_CLASSES_IN]} OR 
        sz.sezione_gsuite IN ( ${studentsParam[FILTER_CLASSES_IN]} ) )
      AND (1=${studentsParam[FLAG_CLASSES_LIKE]} OR 
        sz.sezione_gsuite LIKE '${studentsParam[FILTER_CLASSES_LIKE]}' )
      AND (1=${studentsParam[FLAG_CLASSES_NOT_LIKE]} OR 
        sz.sezione_gsuite NOT LIKE '${studentsParam[FILTER_CLASSES_NOT_LIKE]}' )
      AND (1=${studentsParam[FLAG_SUPERVISORS_EXISTS]} OR 
        ( sz.email_coordinatore IS NOT NULL AND LOWER( email_coordinatore) != '' ) )
      AND (1=${studentsParam[FLAG_SUPERVISORS_NOT_EXISTS]} OR 
        ( sz.email_coordinatore IS NULL OR LOWER(email_coordinatore) = '' ) )
    ORDER BY ${studentsParam[ORDERING]} ASC
  " 
  # echo "-- $queryParam"
}

function query::queryStudentiTutti {
  # Questa query filtra gli studenti per i campi "cl" e "addr_argo",
  # dando priorità alla configurazione dell'ambiente in modo 
  # da poter configurare di lavorare solo sulle classi scelte 
  local queryParam
  queryParam="$(query::defaultStudentsParam)"
  
  # clona mappa
  local -A studentsParam=()
  eval "$queryParam"

  # modifica mappa
  studentsParam[FIELDS]="${1:-${studentsParam[FIELDS]}}"
  studentsParam[ORDERING]="${2:-${studentsParam[ORDERING]}}"
  studentsParam[TABLE]="${3:-${studentsParam[TABLE]}}"

  # clona mappa modificata
  queryParam="$(declare -p "studentsParam")"

  local query
  query="$(query::getQueryStudenti "$queryParam")"
  echo "$query"
}

function query::queryStudentiDiurnoTutti {
  # Questa query filtra gli studenti per i campi "cl" e "addr_argo",
  # dando priorità alla configurazione dell'ambiente in modo 
  # da poter configurare di lavorare solo sulle classi scelte 
  local queryParam
  queryParam="$(query::defaultStudentsParam)"
  
  # clona mappa
  local -A studentsParam=()
  eval "$queryParam"

  # modifica mappa
  studentsParam[FIELDS]="${1:-${studentsParam[FIELDS]}}"
  studentsParam[ORDERING]="${2:-${studentsParam[ORDERING]}}"
  studentsParam[TABLE]="${3:-${studentsParam[TABLE]}}"

  # modifico filtro sezioni per il solo diurno
  studentsParam[FLAG_ADDRESS_ARGO_IN]="$FLAG_ON"
  studentsParam[FILTER_ADDRESS_ARGO_IN]="$SQL_SEZIONI_DIURNO"

  # clona mappa modificata
  queryParam="$(declare -p "studentsParam")"

  local query
  query="$(query::getQueryStudenti "$queryParam")"
  echo "$query"
}

function query::queryStudentiSirioTutti {
  # Questa query filtra gli studenti per i campi "cl" e "addr_argo",
  # dando priorità alla configurazione dell'ambiente in modo 
  # da poter configurare di lavorare solo sulle classi scelte 
  local queryParam
  queryParam="$(query::defaultStudentsParam)"
  
  # clona mappa
  local -A studentsParam=()
  eval "$queryParam"

  # modifica mappa
  studentsParam[FIELDS]="${1:-${studentsParam[FIELDS]}}"
  studentsParam[ORDERING]="${2:-${studentsParam[ORDERING]}}"
  studentsParam[TABLE]="${3:-${studentsParam[TABLE]}}"

  # modifico filtro sezioni per il solo diurno
  studentsParam[FLAG_ADDRESS_ARGO_IN]="$FLAG_ON"
  studentsParam[FILTER_ADDRESS_ARGO_IN]="$SQL_SEZIONI_SERALE"

  # clona mappa modificata
  queryParam="$(declare -p "studentsParam")"

  local query
  query="$(query::getQueryStudenti "$queryParam")"
  echo "$query"
}

function query::queryStudentiTuttiEscludiConfigurazioneAmbiente {
  # Questa query NON filtra gli studenti per i campi "cl" e "addr_argo",
  # la configurazione dell'ambiente NON ha priorità e 
  # non è possibile lavorare solo sulle classi scelte 
  local queryParam
  queryParam="$(query::defaultStudentsParam)"
  
  # clona mappa
  local -A studentsParam=()
  eval "$queryParam"

  # modifica mappa
  studentsParam[FIELDS]="${1:-${studentsParam[FIELDS]}}"
  studentsParam[ORDERING]="${2:-${studentsParam[ORDERING]}}"
  studentsParam[TABLE]="${3:-${studentsParam[TABLE]}}"

  # Toglie la priorità alla configurazione impostata
  # disabilitando i filtri sulle classi indicate in configurazione
  studentsParam[FLAG_YEARS_IN]="$FLAG_OFF"
  studentsParam[FLAG_ADDRESS_ARGO_IN]="$FLAG_OFF"

  # clona mappa modificata
  queryParam="$(declare -p "studentsParam")"

  local query
  query="$(query::getQueryStudenti "$queryParam")"
  echo "$query"
}

function query::queryStudentiTabellaDiplomatiTutti {
  local queryParam
  queryParam="$(query::defaultStudentsParam)"
  
  # clona mappa
  local -A studentsParam=()
  eval "$queryParam"

  # modifica mappa
  studentsParam[FIELDS]="${1:-${studentsParam[FIELDS]}}"
  studentsParam[ORDERING]="${2:-${studentsParam[ORDERING]}}"
  studentsParam[TABLE]="${3:-${studentsParam[TABLE]}}"

  # necessario per evitare filtro di default per anno e indirizzo
  # FIXME probabilmente non sono piu necessari questi primi due flag
  studentsParam[FLAG_ADDRESS_ARGO_IN]="$FLAG_OFF"
  studentsParam[FLAG_YEARS_IN]="$FLAG_OFF"
  studentsParam[FILTER_YEARS_IN]=" 6 "

  # clona mappa modificata
  queryParam="$(declare -p "studentsParam")"

  local query
  query="$(query::getQueryStudenti "$queryParam")"
  echo "$query"
}

function query::queryStudentiNonCancellatiConEmail {
  local queryParam
  queryParam="$(query::defaultStudentsParam)"
  
  # clona mappa
  local -A studentsParam=()
  eval "$queryParam"

  # modifica mappa
  studentsParam[FIELDS]="${1:-${studentsParam[FIELDS]}}"
  studentsParam[ORDERING]="${2:-${studentsParam[ORDERING]}}"
  studentsParam[TABLE]="${3:-${studentsParam[TABLE]}}"
  studentsParam[FLAG_NON_CANCELLATO]="$FLAG_ON"
  studentsParam[FLAG_EMAIL_GSUITE_EXISTS]="$FLAG_ON"
  studentsParam[FLAG_EMAIL_GSUITE_PREFIX_IN]="$FLAG_ON"
  studentsParam[FILTER_EMAIL_GSUITE_PREFIX_IN]=" 's.' "

  # clona mappa modificata
  queryParam="$(declare -p "studentsParam")"

  local query
  query="$(query::getQueryStudenti "$queryParam")"
  echo "$query"
}

function query::queryStudentiDellaClasseNonCancellati {
  local queryParam
  queryParam="$(query::defaultStudentsParam)"
  
  # clona mappa
  local -A studentsParam=()
  eval "$queryParam"

  # modifica mappa
  studentsParam[FIELDS]="${1:-${studentsParam[FIELDS]}}"
  studentsParam[ORDERING]="${2:-${studentsParam[ORDERING]}}"
  studentsParam[FLAG_NON_CANCELLATO]="$FLAG_ON"
  studentsParam[FLAG_CLASSES_IN]="$FLAG_ON"
  studentsParam[FILTER_CLASSES_IN]="${3:-${studentsParam[FILTER_CLASSES_IN]}}"
  studentsParam[TABLE]="${4:-${studentsParam[TABLE]}}"

  # clona mappa modificata
  queryParam="$(declare -p "studentsParam")"

  local query
  query="$(query::getQueryStudenti "$queryParam")"
  echo "$query"
}

function query::queryStudentiDellaClasseNonCancellatiConEmail {
  local queryParam
  queryParam="$(query::defaultStudentsParam)"
  
  # clona mappa
  local -A studentsParam=()
  eval "$queryParam"

  # modifica mappa
  studentsParam[FIELDS]="${1:-${studentsParam[FIELDS]}}"
  studentsParam[ORDERING]="${2:-${studentsParam[ORDERING]}}"
  studentsParam[FLAG_NON_CANCELLATO]="$FLAG_ON"
  studentsParam[FLAG_EMAIL_GSUITE_EXISTS]="$FLAG_ON"
  studentsParam[FLAG_EMAIL_GSUITE_PREFIX_IN]="$FLAG_ON"
  studentsParam[FILTER_EMAIL_GSUITE_PREFIX_IN]=" 's.' "
  studentsParam[FLAG_CLASSES_IN]="$FLAG_ON"
  studentsParam[FILTER_CLASSES_IN]="${3:-${studentsParam[FILTER_CLASSES_IN]}}"
  studentsParam[TABLE]="${4:-${studentsParam[TABLE]}}"


  # clona mappa modificata
  queryParam="$(declare -p "studentsParam")"

  local query
  query="$(query::getQueryStudenti "$queryParam")"
  echo "$query"
}

function query::incrementYearDiplomati() {
  echo "
    UPDATE $TABELLA_STUDENTI_DIPLOMATI 
    SET cl = 6;
  "
}

function query::queryStudentiDellAnnoNonCancellatiConEmail {
  local queryParam
  queryParam="$(query::defaultStudentsParam)"
  
  # clona mappa
  local -A studentsParam=()
  eval "$queryParam"

  # modifica mappa
  studentsParam[FIELDS]="${1:-${studentsParam[FIELDS]}}"
  studentsParam[ORDERING]="${2:-${studentsParam[ORDERING]}}"
  studentsParam[FLAG_NON_CANCELLATO]="$FLAG_ON"
  studentsParam[FLAG_EMAIL_GSUITE_EXISTS]="$FLAG_ON"
  studentsParam[FLAG_EMAIL_GSUITE_PREFIX_IN]="$FLAG_ON"
  studentsParam[FILTER_EMAIL_GSUITE_PREFIX_IN]=" 's.' "
  studentsParam[FLAG_YEARS_IN]="$FLAG_ON"
  studentsParam[FILTER_YEARS_IN]="${3:-${studentsParam[FILTER_YEARS_IN]}}"

  # clona mappa modificata
  queryParam="$(declare -p "studentsParam")"

  local query
  query="$(query::getQueryStudenti "$queryParam")"
  echo "$query"
}

function query::queryStudentiSenzaEmail {
  local queryParam
  queryParam="$(query::defaultStudentsParam)"
  
  # clona mappa
  local -A studentsParam=()
  eval "$queryParam"

  # modifica mappa
  studentsParam[FIELDS]="${1:-${studentsParam[FIELDS]}}"
  studentsParam[ORDERING]="${2:-${studentsParam[ORDERING]}}"
  studentsParam[FLAG_EMAIL_GSUITE_NOT_EXISTS]="$FLAG_ON"

  # clona mappa modificata
  queryParam="$(declare -p "studentsParam")"

  local query
  query="$(query::getQueryStudenti "$queryParam")"
  echo "$query"
}

function query::queryStudentiNonCancellatiIscrittiInPeriodo {
  local queryParam
  queryParam="$(query::defaultStudentsParam)"
  
  # clona mappa
  local -A studentsParam=()
  eval "$queryParam"

  # modifica mappa
  studentsParam[FIELDS]="${1:-${studentsParam[FIELDS]}}"
  studentsParam[ORDERING]="${2:-${studentsParam[ORDERING]}}"
  studentsParam[FLAG_AGGIUNTO_IL]="$FLAG_ON"
  studentsParam[FLAG_NON_CANCELLATO]="$FLAG_ON"
  studentsParam[FLAG_EMAIL_GSUITE_EXISTS]="$FLAG_ON"
  studentsParam[FLAG_EMAIL_GSUITE_PREFIX_IN]="$FLAG_ON"
  studentsParam[FILTER_EMAIL_GSUITE_PREFIX_IN]=" 's.' "

  # clona mappa modificata
  queryParam="$(declare -p "studentsParam")"

  local query
  query="$(query::getQueryStudenti "$queryParam")"
  echo "$query"
}

function query::queryStudentiDiurnoNonCancellatiIscrittiInPeriodo {
  local queryParam
  queryParam="$(query::defaultStudentsParam)"
  
  # clona mappa
  local -A studentsParam=()
  eval "$queryParam"

  # modifica mappa
  studentsParam[FIELDS]="${1:-${studentsParam[FIELDS]}}"
  studentsParam[ORDERING]="${2:-${studentsParam[ORDERING]}}"
  studentsParam[FLAG_AGGIUNTO_IL]="$FLAG_ON"
  studentsParam[FLAG_NON_CANCELLATO]="$FLAG_ON"
  studentsParam[FLAG_CLASSES_NOT_LIKE]="$FLAG_ON"
  studentsParam[FILTER_CLASSES_NOT_LIKE]="%_sirio"
  studentsParam[FLAG_EMAIL_GSUITE_PREFIX_IN]="$FLAG_ON"
  studentsParam[FILTER_EMAIL_GSUITE_PREFIX_IN]=" 's.' "

  # clona mappa modificata
  queryParam="$(declare -p "studentsParam")"

  local query
  query="$(query::getQueryStudenti "$queryParam")"
  echo "$query"
}

function query::queryStudentiSeraleNonCancellatiIscrittiInPeriodo {
  local queryParam
  queryParam="$(query::defaultStudentsParam)"
  
  # clona mappa
  local -A studentsParam=()
  eval "$queryParam"

  # modifica mappa
  studentsParam[FIELDS]="${1:-${studentsParam[FIELDS]}}"
  studentsParam[ORDERING]="${2:-${studentsParam[ORDERING]}}"
  studentsParam[FLAG_AGGIUNTO_IL]="$FLAG_ON"
  studentsParam[FLAG_NON_CANCELLATO]="$FLAG_ON"
  studentsParam[FLAG_CLASSES_LIKE]="$FLAG_ON"
  studentsParam[FILTER_CLASSES_LIKE]="%_sirio"
  studentsParam[FLAG_EMAIL_GSUITE_EXISTS]="$FLAG_ON"
  studentsParam[FLAG_EMAIL_GSUITE_PREFIX_IN]="$FLAG_ON"
  studentsParam[FILTER_EMAIL_GSUITE_PREFIX_IN]=" 's.' "

  # clona mappa modificata
  queryParam="$(declare -p "studentsParam")"

  local query
  query="$(query::getQueryStudenti "$queryParam")"
  echo "$query"
}

function query::queryStudentiDellAnnoNonCancellatiIscrittiInPeriodo {
  local queryParam
  queryParam="$(query::defaultStudentsParam)"
  
  # clona mappa
  local -A studentsParam=()
  eval "$queryParam"

  # modifica mappa
  studentsParam[FIELDS]="${1:-${studentsParam[FIELDS]}}"
  studentsParam[ORDERING]="${2:-${studentsParam[ORDERING]}}"
  studentsParam[FLAG_AGGIUNTO_IL]="$FLAG_ON"
  studentsParam[FLAG_NON_CANCELLATO]="$FLAG_ON"
  studentsParam[FLAG_YEARS_IN]="$FLAG_ON"
  studentsParam[FILTER_YEARS_IN]=" '$3' "
  studentsParam[FLAG_EMAIL_GSUITE_EXISTS]="$FLAG_ON"
  studentsParam[FLAG_EMAIL_GSUITE_PREFIX_IN]="$FLAG_ON"
  studentsParam[FILTER_EMAIL_GSUITE_PREFIX_IN]=" 's.' "

  # clona mappa modificata
  queryParam="$(declare -p "studentsParam")"

  local query
  query="$(query::getQueryStudenti "$queryParam")"
  echo "$query"
}

function query::queryStudentiDellaClasseNonCancellatiIscrittiInPeriodo {
  local queryParam
  queryParam="$(query::defaultStudentsParam)"
  
  # clona mappa
  local -A studentsParam=()
  eval "$queryParam"

  # modifica mappa
  studentsParam[FIELDS]="${1:-${studentsParam[FIELDS]}}"
  studentsParam[ORDERING]="${2:-${studentsParam[ORDERING]}}"
  studentsParam[FLAG_AGGIUNTO_IL]="$FLAG_ON"
  studentsParam[FLAG_NON_CANCELLATO]="$FLAG_ON"
  studentsParam[FLAG_CLASSES_IN]="$FLAG_ON"
  studentsParam[FILTER_CLASSES_IN]=" '$3' "
  studentsParam[FLAG_EMAIL_GSUITE_EXISTS]="$FLAG_ON"
  studentsParam[FLAG_EMAIL_GSUITE_PREFIX_IN]="$FLAG_ON"
  studentsParam[FILTER_EMAIL_GSUITE_PREFIX_IN]=" 's.' "

  # clona mappa modificata
  queryParam="$(declare -p "studentsParam")"

  local query
  query="$(query::getQueryStudenti "$queryParam")"
  echo "$query"
}

function query::queryStudentiCancellatiInPeriodo {
  local queryParam
  queryParam="$(query::defaultStudentsParam)"
  
  # clona mappa
  local -A studentsParam=()
  eval "$queryParam"

  # modifica mappa
  studentsParam[FIELDS]="${1:-${studentsParam[FIELDS]}}"
  studentsParam[ORDERING]="${2:-${studentsParam[ORDERING]}}"
  studentsParam[FLAG_CANCELLATO_IL]="$FLAG_ON"
  studentsParam[FLAG_EMAIL_GSUITE_PREFIX_IN]="$FLAG_ON"
  studentsParam[FILTER_EMAIL_GSUITE_PREFIX_IN]=" 's.' "

  # clona mappa modificata
  queryParam="$(declare -p "studentsParam")"

  local query
  query="$(query::getQueryStudenti "$queryParam")"
  echo "$query"
}

function query::cfStudentiDuplicati {
  local queryParam
  queryParam="$(query::defaultStudentsParam)"
  
  # clona mappa
  local -A studentsParam=()
  eval "$queryParam"

  # modifica mappa
  studentsParam[FIELDS]="UPPER(cod_fisc) AS cod_fisc"
  studentsParam[ORDERING]="UPPER(cod_fisc)"

  # clona mappa modificata
  queryParam="$(declare -p "studentsParam")"

  local query
  query="$(query::getQueryStudenti "$queryParam")"

  query="
  SELECT group_concat(quote(cod_fisc), ',') AS cod_fisc
  FROM (
    SELECT DISTINCT UPPER(cod_fisc) AS cod_fisc
    FROM (
      $query
    ) 
    GROUP BY UPPER(cod_fisc)
    HAVING COUNT(*) > 1
  ) 
  ORDER BY cod_fisc
  "

  echo "$query"
}

function query::emailStudentiDuplicati {
  local queryParam
  queryParam="$(query::defaultStudentsParam)"
  
  # clona mappa
  local -A studentsParam=()
  eval "$queryParam"

  # modifica mappa
  studentsParam[FIELDS]="LOWER(email_gsuite) AS email_gsuite"
  studentsParam[ORDERING]="LOWER(email_gsuite)"
  studentsParam[FLAG_EMAIL_GSUITE_EXISTS]="$FLAG_ON"

  # clona mappa modificata
  queryParam="$(declare -p "studentsParam")"

  local query
  query="$(query::getQueryStudenti "$queryParam")"

  query="
  SELECT group_concat(quote(email_gsuite), ',') AS email_gsuite
  FROM (
    SELECT DISTINCT LOWER(email_gsuite) AS email_gsuite
    FROM (
      $query
    )
    GROUP BY LOWER(email_gsuite)
    HAVING COUNT(*) > 1
  ) 
  ORDER BY email_gsuite
  "

  echo "$query"
}

function query::studentiByCF {
  local queryParam
  queryParam="$(query::defaultStudentsParam)"
  
  # clona mappa
  local -A studentsParam=()
  eval "$queryParam"

  # modifica mappa
  studentsParam[FIELDS]="${1:-${studentsParam[FIELDS]}}"
  studentsParam[ORDERING]="${2:-${studentsParam[ORDERING]}}"
  studentsParam[FLAG_COD_FISC_IN]="$FLAG_ON"
  studentsParam[FILTER_COD_FISC_IN]=" $3 "

  # clona mappa modificata
  queryParam="$(declare -p "studentsParam")"

  local query
  query="$(query::getQueryStudenti "$queryParam")"
  echo "$query"
}

function query::studentiByEmailGSuite {
  local queryParam
  queryParam="$(query::defaultStudentsParam)"
  
  # clona mappa
  local -A studentsParam=()
  eval "$queryParam"

  # modifica mappa
  studentsParam[FIELDS]="${1:-${studentsParam[FIELDS]}}"
  studentsParam[ORDERING]="${2:-${studentsParam[ORDERING]}}"
  studentsParam[FLAG_EMAIL_GSUITE_IN]="$FLAG_ON"
  studentsParam[FILTER_EMAIL_GSUITE_IN]=" $3 "

  # clona mappa modificata
  queryParam="$(declare -p "studentsParam")"

  local query
  query="$(query::getQueryStudenti "$queryParam")"
  echo "$query"
}

function query::numeroStudentiPerClasse {
  local FIELDS="sz.sezione_gsuite AS classe, sz.cl AS anno, sz.letter AS sezione, sz.sez_gsuite AS indirizzo, cognome, nome, LOWER(email_gsuite) AS email "
  local ORDERING="sz.sezione_gsuite"
  
  local query
  query="$(query::queryStudentiNonCancellatiConEmail "$FIELDS" "$ORDERING" )"

  local queryStudentiPerClasse="
    SELECT classe, COUNT(*) AS numero_alunni
    FROM (
      $query
    ) 
    GROUP BY classe -- sz.sezione_gsuite
    ORDER BY classe
  "

  echo "$queryStudentiPerClasse"
}

function query::studentiCambioClasse {
  local queryParam
  queryParam="$(query::defaultStudentsParam)"
  
  # clona mappa
  local -A studentsParam=()
  eval "$queryParam"

  # modifica mappa
  studentsParam[FIELDS]="${1:-${studentsParam[FIELDS]}}"
  studentsParam[ORDERING]="${2:-${studentsParam[ORDERING]}}"

  # clona mappa modificata
  queryParam="$(declare -p "studentsParam")"

  local queryPrecedenti
  queryPrecedenti="$(query::queryStudentiNonCancellatiConEmail " st.*, sz.* " "st.cl, st.sez, st.cod_fisc" "$TABELLA_STUDENTI_PRECEDENTE" )"
  
  local queryAttuali
  queryAttuali="$(query::queryStudentiNonCancellatiConEmail " st.*, sz.* " "st.cl, st.sez, st.cod_fisc")"

  query="
    SELECT ${studentsParam[FIELDS]}
    FROM ( $queryPrecedenti ) as stP
      INNER JOIN ( $queryAttuali ) as stD
      ON stD.email_gsuite = stP.email_gsuite
    WHERE 
      -- cambia classe o sezione
      stP.sezione_gsuite != stD.sezione_gsuite
    ORDER BY ${studentsParam[ORDERING]}
  "

  echo "$query"
}


function query::studentiCambioClasseByYear {
  local queryParam
  queryParam="$(query::defaultStudentsParam)"
  
  # clona mappa
  local -A studentsParam=()
  eval "$queryParam"

  # modifica mappa
  studentsParam[FIELDS]="${1:-${studentsParam[FIELDS]}}"
  studentsParam[ORDERING]="${2:-${studentsParam[ORDERING]}}"
  studentsParam[FLAG_YEARS_IN]="$FLAG_ON"
  studentsParam[FILTER_YEARS_IN]="${3:-${studentsParam[FILTER_YEARS_IN]}}"
  studentsParam[TABLE]="${4:-${studentsParam[TABLE]}}"

  # clona mappa modificata
  queryParam="$(declare -p "studentsParam")"

  local queryPrecedenti
  queryPrecedenti="$(query::queryStudentiDellAnnoNonCancellatiConEmail " st.*, sz.* " "st.cl, st.sez, st.cod_fisc" "${studentsParam[FILTER_YEARS_IN]}" "$TABELLA_STUDENTI_PRECEDENTE" )"
  
  local queryAttuali
  queryAttuali="$(query::queryStudentiDellAnnoNonCancellatiConEmail " st.*, sz.* " "st.cl, st.sez, st.cod_fisc" "${studentsParam[FILTER_YEARS_IN]}" )"

  query="
    SELECT ${studentsParam[FIELDS]}
    FROM ( $queryPrecedenti ) as stP
      INNER JOIN ( $queryAttuali ) as stD
      ON stD.email_gsuite = stP.email_gsuite
    WHERE 
      -- cambia classe o sezione
      stP.sezione_gsuite != stD.sezione_gsuite
    ORDER BY ${studentsParam[ORDERING]}
  "

  echo "$query"
}

# Esempio di come chiamare la funzione
function execDebug {
  if log::level_is_active "DEBUG"; then
    _="$(query::defaultStudentsParam)"

    local query
    query="$(query::numeroStudentiPerClasse )"
    echo "$query"

    $SQLITE_CMD -header -table studenti.db " $query"
  fi
}

execDebug
