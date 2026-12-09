#!/bin/bash

# shellcheck source=./_environment.sh
source "./_environment.sh"
source "./_environment_working_tables.sh"
source "./_maps.sh"

source "./_queryUtentiGSuite.sh"

# File di lavoro con personale versionata alla data indicata
FILE_UTENTI_CSV="$GSUITE_IMPORT_DIR/$TABELLA_UTENTI_GSUITE.csv"

# Query studenti su GSuite non presenti su Argo
PARTIAL_QUERY_STUDENTI_SU_GSUITE_NON_ARGO="
FROM $TABELLA_UTENTI_GSUITE sg 
WHERE 1=1
    -- filtro studenti GSUITE
    AND LOWER(SUBSTR(sg.email_gsuite, 1, MIN(2, LENGTH(sg.email_gsuite)))) IN ('s.')
    AND UPPER(sg.org_unit) IN ('/STUDENTI/DIURNO', '/STUDENTI/SERALE')
    AND LOwER(sg.email_gsuite) NOT IN (
        -- query studenti ARGO NON ritirati
        SELECT LOWER(email_gsuite) AS email_gsuite 
        FROM $TABELLA_STUDENTI
        WHERE 1=1
            AND (email_gsuite IS NOT NULL AND TRIM(email_gsuite) != '')
            -- studenti ARGO NON ritirati
            AND (datar IS NULL OR datar = '')
    )
"

# Query personale su GSuite non in servizio su Argo
QUERY_PERSONALE_SU_GSUITE_NON_ARGO="
    FROM $TABELLA_UTENTI_GSUITE sg 
    WHERE
        -- filtro personale
        LOWER(SUBSTR(sg.email_gsuite, 1, MIN(2, LENGTH(sg.email_gsuite)))) IN ('d.', 'a.')
        AND LOWER(sg.email_gsuite) NOT IN (
            -- personale in servizio
            SELECT LOWER(email_gsuite) 
            FROM $TABELLA_PERSONALE
            WHERE 1=1
                AND (cancellato_il IS NULL OR TRIM(cancellato_il) = '')
        )
"

# Query personale con stato sospeso
QUERY_PERSONALE_SOSPESO="
    FROM $TABELLA_UTENTI_GSUITE
    WHERE 1=1 
        AND UPPER(stato_utente) = 'SUSPENDED'
        -- filtro personale
        AND LOWER(SUBSTR(email_gsuite, 1, MIN(2, LENGTH(email_gsuite)))) IN ('d.', 'a.')
        AND UPPER(org_unit) IN ('/DOCENTI', '/ATA')
"

# Query studenti con stato sospeso
QUERY_STUDENTI_SOSPESI="
    FROM $TABELLA_UTENTI_GSUITE
    WHERE 1=1 
        AND UPPER(stato_utente) = 'SUSPENDED'
        -- filtro personale
        AND LOWER(SUBSTR(email_gsuite, 1, MIN(2, LENGTH(email_gsuite)))) IN ('s.', 'sp')
        AND UPPER(org_unit) IN ('/STUDENTI/DIURNO', '/STUDENTI/SERALE')
"

# Query studenti
QUERY_STUDENTI_DIURNO_OU_ERRATA="
  FROM $TABELLA_STUDENTI sa 
  INNER JOIN $TABELLA_SEZIONI sz 
    ON sa.sez = sz.sez_argo AND sa.cl =sz.cl
  INNER JOIN $TABELLA_UTENTI_GSUITE sg
    ON UPPER(sa.email_gsuite) = UPPER(sg.email_gsuite) 
  WHERE 
      -- filtri sezioni
      1=1 
      AND sz.cl IN ( $SQL_FILTRO_ANNI ) 
      AND sz.addr_argo IN ( $SQL_FILTRO_SEZIONI )
      -- filtro studenti
      AND LOWER(SUBSTR(sg.email_gsuite, 1, MIN(2, LENGTH(sg.email_gsuite)))) IN ('s.')
      -- filtro studenti diurno / serale
      AND sz.sez_argo NOT LIKE '%_sirio'
      -- filtro unità organizzativa
      AND sg.org_unit NOT IN ('/STUDENTI/DIURNO') "

QUERY_STUDENTI_SERALE_OU_ERRATA="
  FROM $TABELLA_STUDENTI sa 
  INNER JOIN $TABELLA_SEZIONI sz 
    ON sa.sez = sz.sez_argo AND sa.cl =sz.cl
  INNER JOIN $TABELLA_UTENTI_GSUITE sg
    ON UPPER(sa.email_gsuite) = UPPER(sg.email_gsuite) 
  WHERE 
      -- filtri sezioni
      1=1 
      AND sz.cl IN ( $SQL_FILTRO_ANNI ) 
      AND sz.addr_argo IN ( $SQL_FILTRO_SEZIONI )
      -- filtro studenti
      AND LOWER(SUBSTR(sg.email_gsuite, 1, MIN(2, LENGTH(sg.email_gsuite)))) IN ('s.')
      -- filtro studenti diurno / serale
      AND sz.sez_argo LIKE '%_sirio'
      -- filtro unità organizzativa
      AND sg.org_unit NOT IN ('/STUDENTI/SERALE') "

QUERY_PERSONALE_OU_ERRATA="
FROM $TABELLA_UTENTI_GSUITE t
    INNER JOIN $TABELLA_PERSONALE p
    ON UPPER(t.email_gsuite) = UPPER(p.email_gsuite) 
WHERE 
    1 = 1
    AND (p.email_gsuite IS NOT NULL AND TRIM(p.email_gsuite) != '') 
    -- filtro personale inserito e non cancellato
    AND ( p.aggiunto_il IS NOT NULL AND TRIM(p.aggiunto_il) != ''
        AND p.aggiunto_il BETWEEN '$PERIODO_PERSONALE_DA' AND '$PERIODO_PERSONALE_A'
    ) 
    AND (p.cancellato_il IS NULL OR TRIM(p.cancellato_il) = '')
"

QUERY_STUDENTI_ACCESSO_ACCOUNT="
  FROM $TABELLA_STUDENTI sa 
  INNER JOIN $TABELLA_SEZIONI sz 
    ON sa.sez = sz.sez_argo AND sa.cl =sz.cl
  INNER JOIN $TABELLA_UTENTI_GSUITE sg
    ON UPPER(sa.email_gsuite) = UPPER(sg.email_gsuite) 
  WHERE 
      1 = 1
      AND (sa.email_gsuite IS NOT NULL AND TRIM(sa.email_gsuite) != '') 
      -- filtro studenti
      AND LOWER(SUBSTR(sg.email_gsuite, 1, MIN(2, LENGTH(sg.email_gsuite)))) IN ('s.')
      AND (sa.datar IS NULL OR TRIM(sa.datar) = '')
"

# Funzione per mostrare il menu
show_menu() {
    echo "Gestione tabella di tutti gli utenti GSuite"
    echo "-------------"
    echo "1. Cancello e ricreo la tabella di tutti gli utenti GSuite"
    echo "2. Importo e normalizzo i dati dal file CSV"
    echo "3. Visualizza utenti segnati come disabilitati"
    echo "4. Disabilita su GSuite il personale segnato come disabilitato"
    echo "5. Cancella su GSuite il personale segnato come disabilitato"
    echo "6. Visualizza studenti da disabilitare perche presenti su GSuite e NON su Argo"
    echo "7. Disabilita studenti presenti su GSuite e NON su Argo"
    echo "8. Cancella su GSuite il personale segnato come disabilitato"
    echo "10. Esporta conteggio di studenti che non fanno accesso da tanto tempo"
    echo "12. Visualizza personale su GSuite e non su Argo"
    echo "14. Visualizza studenti diurno con OU errata"
    echo "15. Sposta studenti diurno con OU errata su OU 'Diurno'"
    echo "16. Visualizza studenti serale con OU errata"
    echo "17. Sposta studenti serale con OU errata su OU 'Serale'"
    echo "18. Visualizza personale con OU errata"
    echo "19. Sposta personale con OU errata"
    echo "22. Visualizza tutti gli utenti"
    echo "23. Visualizza studenti con org unit errata"
    echo "24. Visualizza docenti con org unit errata"
    echo "25. Visualizza personale ATA con org unit errata"
    echo "26. Visualizza studenti DIURNO con org unit errata"
    echo "27. Visualizza studenti in Argo e non in GSuite "
    echo "28. Visualizza studenti in GSuite e non in Argo"
    echo "29. Visualizza studenti SIRIO con org unit errata"
    echo "30. Sposta studenti diurno con OU errata su OU 'Diurno'"
    echo "31. Sposta studenti serale con OU errata su OU 'Serale'"
    echo "32. Cancella gli studenti presenti in GSuite e non in Argo"

    echo "20. Esci"
}

# Funzione principale
main() {
  local query

    while true; do
        show_menu
        read -p "Scegli un'opzione (1-20): " -r choice
        
        case $choice in
            1)
                echo "1. Cancello e ricreo la tabella degli utenti GSuite"
                
                # Cancello la tabella
                query="$(queryGSuite::dropTableIfExists )"
                $RUN_CMD_WITH_QUERY --command "executeQuery" --group " NO; " --query "$query"

                # Creo la tabella
                query="$(queryGSuite::createTableIfNotExists )"
                $RUN_CMD_WITH_QUERY --command "executeQuery" --group " NO; " --query "$query"
            ;;
            2)
                echo "2. Importo e normalizzo i dati dal file CSV $FILE_UTENTI_CSV ..."
                
                # Importa CSV dati
                $RUN_CMD_WITH_QUERY --command "executeQuery" --group " NO; " --query ".import --skip 1 $FILE_UTENTI_CSV $TABELLA_UTENTI_GSUITE"

                echo "Normalizzo i campi di tipo testo"
                query="$(queryGSuite::normalizeFields )"
                $RUN_CMD_WITH_QUERY --command "executeQuery" --group " NO; " --query "$query"

                echo "Normalizzo data ultimo login"
                query="$(queryGSuite::normalizeLastLogin )";
                $RUN_CMD_WITH_QUERY --command "executeQuery" --group " NO; " --query "$query"
                  
                echo "Normalizzo data ultimo login per utenti mai loggati"
                query="$(queryGSuite::normalizeLastLoginNeverLoggedIn )"
                $RUN_CMD_WITH_QUERY --command "executeQuery" --group " NO; " --query "$query"
            ;;
            3)
                echo "3. Visualizza utenti segnati come disabilitati"

                $SQLITE_CMD -header -table studenti.db "
                SELECT UPPER(cognome) AS cognome, UPPER(nome) AS nome, 
                    LOWER(org_unit) AS org_unit, LOWER(email_gsuite) AS email_gsuite, 
                    UPPER(stato_utente) AS stato_utente
                $QUERY_PERSONALE_SOSPESO
                ORDER BY UPPER(cognome);"

                echo " "
                $SQLITE_CMD -header -table studenti.db "
                SELECT UPPER(cognome) AS cognome, UPPER(nome) AS nome, 
                    LOWER(org_unit) AS org_unit, LOWER(email_gsuite) AS email_gsuite, 
                    UPPER(stato_utente) AS stato_utente
                $QUERY_STUDENTI_SOSPESI
                ORDER BY UPPER(cognome);"
                ;;
            4)
                echo "4. Disabilita su GSuite il personale segnato come disabilitato"

                $RUN_CMD_WITH_QUERY --command suspendUsers --group " NO " --query "
                SELECT LOWER(email_gsuite) AS email_gsuite
                $QUERY_PERSONALE_SOSPESO
                ORDER BY UPPER(cognome);"
                ;;
            5)
                echo "5. Cancella su GSuite il personale segnato come disabilitato"

                $RUN_CMD_WITH_QUERY --command deleteUsers --group " NO " --query "
                SELECT LOWER(email_gsuite) AS email_gsuite
                $QUERY_PERSONALE_SOSPESO
                ORDER BY UPPER(cognome);"
                ;;
            6)
                echo "6. Visualizza (ed esporta) studenti da disabilitare perche presenti su GSuite e NON su Argo"

                mkdir -p "$EXPORT_DIR_DATE"

                $SQLITE_CMD -header -table studenti.db "
                SELECT LOWER(sg.email_gsuite) AS email_gsuite
                $PARTIAL_QUERY_STUDENTI_SU_GSUITE_NON_ARGO
                ORDER BY LOWER(sg.email_gsuite); "

                $SQLITE_CMD -header -csv studenti.db "
                SELECT LOWER(sg.email_gsuite) AS email_gsuite
                $PARTIAL_QUERY_STUDENTI_SU_GSUITE_NON_ARGO
                ORDER BY LOWER(sg.email_gsuite); " > "$EXPORT_DIR_DATE/studenti_disabilitare_$CURRENT_DATE.csv"
                ;;
            7)
                echo "7. Disabilita studenti presenti su GSuite e NON su Argo"

                $SQLITE_CMD -header -table studenti.db "
                UPDATE $TABELLA_UTENTI_GSUITE
                SET stato_utente = 'SUSPENDED'
                WHERE LOWER(email_gsuite) IN (
                    SELECT LOWER(sg.email_gsuite) AS email_gsuite
                    $PARTIAL_QUERY_STUDENTI_SU_GSUITE_NON_ARGO
                ); "
                ;;
            8)
                echo "8. Cancella su GSuite il personale segnato come disabilitato"

                $RUN_CMD_WITH_QUERY --command deleteUsers --group " NO " --query "
                SELECT LOWER(email_gsuite) AS email_gsuite
                $QUERY_STUDENTI_SOSPESI
                ORDER BY UPPER(cognome);"
                ;;
            10)
                echo "10. Esporta conteggio di studenti che non fanno accesso da tanto tempo"

                mkdir -p "$EXPORT_DIR_DATE"

                $RUN_CMD_WITH_QUERY --command "executeQuery" --group " NO; " --query "
                    SELECT sz.sezione_gsuite, COUNT(*) AS numero_studenti
                    $QUERY_STUDENTI_ACCESSO_ACCOUNT
                        AND sg.ultimo_login < '$LIMITE_ULTIMO_ACCESSO'
                    GROUP BY sz.sezione_gsuite
                    ORDER BY sz.sezione_gsuite
                " > "$EXPORT_DIR_DATE/conteggio_non_accesso.csv"
                ;;
            12)
                echo "12. Visualizza personale su GSuite e non su Argo"

                $SQLITE_CMD -header -table studenti.db "SELECT UPPER(sg.cognome) as cognome, UPPER(sg.nome) as nome, LOWER(sg.org_unit) as org_unit, LOWER(sg.email_gsuite) as email_gsuite $QUERY_PERSONALE_SU_GSUITE_NON_ARGO 
                ORDER BY UPPER(sg.cognome);"
                ;;
            14)
                echo "Visualizza studenti diurno con OU errata"

                $RUN_CMD_WITH_QUERY --command "executeQuery" --group " NO; " --query  "SELECT sa.email_gsuite, sg.org_unit, sz.sezione_gsuite $QUERY_STUDENTI_DIURNO_OU_ERRATA ORDER BY sa.email_gsuite;"
                ;;
            15)
                echo "Sposta studenti diurno con OU errata su OU 'Diurno'"

                $RUN_CMD_WITH_QUERY --command moveUsersToOU --group "/Studenti/Diurno" --query "SELECT sa.email_gsuite $QUERY_STUDENTI_DIURNO_OU_ERRATA ORDER BY sa.email_gsuite;"
                ;;
            16)
                echo "Visualizza studenti serale con OU errata"

                $RUN_CMD_WITH_QUERY --command "executeQuery" --group " NO; " --query  "SELECT sa.email_gsuite, sg.org_unit, sz.sezione_gsuite $QUERY_STUDENTI_SERALE_OU_ERRATA ORDER BY sa.email_gsuite;"
                ;;
            17)
                echo "Sposta studenti serale con OU errata su OU 'Serale'"

                $RUN_CMD_WITH_QUERY --command moveUsersToOU --group "/Studenti/Serale" --query "SELECT sa.email_gsuite $QUERY_STUDENTI_SERALE_OU_ERRATA ORDER BY sa.email_gsuite;"
                ;;
            18)
                echo "18. Visualizza personale con OU errata"

                $RUN_CMD_WITH_QUERY --command executeQuery --group " NO " --query "
                SELECT UPPER(t.cognome) as cognome, UPPER(t.nome) as nome, LOWER(t.org_unit) as org_unit, LOWER(t.email_gsuite) as email_gsuite 
                $QUERY_PERSONALE_OU_ERRATA 
                  -- filtro personale docente
                  AND UPPER(p.tipo_personale) = UPPER('docente')
                  AND LOWER(SUBSTR(p.email_gsuite, 1, MIN(2, LENGTH(p.email_gsuite)))) IN ('d.')
                  AND LOWER(t.org_unit) NOT IN ('/docenti')  
                ORDER BY p.email_gsuite;"

                $RUN_CMD_WITH_QUERY --command executeQuery --group " NO " --query "
                SELECT UPPER(t.cognome) as cognome, UPPER(t.nome) as nome, LOWER(t.org_unit) as org_unit, LOWER(t.email_gsuite) as email_gsuite
                $QUERY_PERSONALE_OU_ERRATA 
                  -- filtro personale ATA
                  AND UPPER(p.tipo_personale) = UPPER('ata')
                  AND LOWER(SUBSTR(p.email_gsuite, 1, MIN(2, LENGTH(p.email_gsuite)))) IN ('a.')
                  AND LOWER(t.org_unit) NOT IN ('/ata')  
                ORDER BY p.email_gsuite;"
                ;;
            19)
                echo "19. Sposta personale con OU errata"

                $RUN_CMD_WITH_QUERY --command moveUsersToOU --group "/docenti" --query "
                SELECT p.email_gsuite 
                $QUERY_PERSONALE_OU_ERRATA 
                  -- filtro personale docente
                  AND UPPER(p.tipo_personale) = UPPER('docente')
                  AND LOWER(SUBSTR(p.email_gsuite, 1, MIN(2, LENGTH(p.email_gsuite)))) IN ('d.')
                  AND LOWER(t.org_unit) NOT IN ('/docenti')  
                ORDER BY p.email_gsuite;"

                $RUN_CMD_WITH_QUERY --command moveUsersToOU --group "/ATA" --query "
                SELECT p.email_gsuite 
                $QUERY_PERSONALE_OU_ERRATA 
                  -- filtro personale ATA
                  AND UPPER(p.tipo_personale) = UPPER('ata')
                  AND LOWER(SUBSTR(p.email_gsuite, 1, MIN(2, LENGTH(p.email_gsuite)))) IN ('a.')
                  AND LOWER(t.org_unit) NOT IN ('/ata')  
                ORDER BY p.email_gsuite;"
                ;;
            20)
                echo "Arrivederci!"
                exit 0
                ;;
            22)
                echo "22 Visualizza tutti gli utenti"

                query="$(queryGSuite::utentiGSuiteTutti "nome, cognome, email_gsuite" )"
                $SQLITE_CMD -header -table studenti.db "$query"
            ;;
            23)
                echo "23 Visualizza studenti con org unit errata"

                query="$(queryGSuite::studentiOrgUnitErrata "nome, cognome, email_gsuite, org_unit" )"
                echo "$query"
                $SQLITE_CMD -header -table studenti.db "$query"
            ;;
            24)
                echo "24 Visualizza docenti con org unit errata"

                query="$(queryGSuite::docentiOrgUnitErrata "nome, cognome, email_gsuite, org_unit" )"
                $SQLITE_CMD -header -table studenti.db "$query"
            ;;
            25)
                echo "25 Visualizza personale ATA con org unit errata"

                query="$(queryGSuite::ataOrgUnitErrata "nome, cognome, email_gsuite, org_unit" )"
                $SQLITE_CMD -header -table studenti.db "$query"
            ;;
            26)
                echo "26 Visualizza studenti DIURNO con org unit errata"

                query="$(queryGSuite::studentiArgoDiurnoOrgUnitErrata "sg.email_gsuite, sg.org_unit, sa.cognome, sa.nome" )"
                $SQLITE_CMD -header -table studenti.db "$query"
            ;;
            27)
                echo "27 Visualizza studenti in Argo e non in GSuite"

                query="$(queryGSuite::studentiArgoNonGSuite "sa.nome, sa.cognome, sa.sezione_gsuite" )"

                echo "$query"
                $SQLITE_CMD -header -table studenti.db "$query;"
            ;;
            28)
                echo "28 Visualizza studenti in GSuite e non in Argo"

                query="$(queryGSuite::studentiGSuiteNonArgo "sg.nome, sg.cognome, sg.email_gsuite, sg.org_unit, sg.ultimo_login" )"
                $SQLITE_CMD -header -table studenti.db "$query;"
            ;;
            29)
                echo "29 Visualizza studenti SIRIO con org unit errata"

                query="$(queryGSuite::studentiArgoSirioOrgUnitErrata "sg.email_gsuite, sg.org_unit, sa.cognome, sa.nome" )"
                $SQLITE_CMD -header -table studenti.db "$query"
            ;;
            30)
                echo "30. Sposta studenti diurno con OU errata su OU 'Diurno'"

                query="$(queryGSuite::studentiArgoDiurnoOrgUnitErrata "sg.email_gsuite" )"
                $RUN_CMD_WITH_QUERY --command moveUsersToOU --group "/Studenti/Diurno" --query "$query"
            ;;
            31)
                echo "31. Sposta studenti serale con OU errata su OU 'Serale'"

                query="$(queryGSuite::studentiArgoSirioOrgUnitErrata "sg.email_gsuite" )"
                $RUN_CMD_WITH_QUERY --command moveUsersToOU --group "/Studenti/Serale" --query "$query"
            ;;
            32)
                echo "32. Cancella gli studenti presenti in GSuite e non in Argo"

                query="$(queryGSuite::studentiGSuiteNonArgo "sg.email_gsuite" )"
                $RUN_CMD_WITH_QUERY --command deleteUsers --group " NO " --query "$query;"
            ;;
            *)
                echo "Opzione non valida. Per favore, scegli un numero tra 1 e 20."
                sleep 1
                ;;
        esac
        
        # Pausa per permettere all'utente di leggere il risultato
        read -p "Premi Invio per continuare..." -r _
    done
}

# Avvia la funzione principale
main
