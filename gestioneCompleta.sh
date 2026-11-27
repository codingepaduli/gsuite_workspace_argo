#!/bin/bash

# shellcheck source=./_environment.sh
source "./_environment.sh"
source "./_environment_working_tables.sh"
source "./_maps.sh"

# Funzione per mostrare il menu
show_menu() {
    echo "Gestione completa"
    echo "-------------"
    echo "Esecuzione in DRY-RUN mode: $dryRunFlag"
    echo "-------------"
    echo "0. Creo le tabelle, importo gli studenti"
    echo "1. Eseguo script aggiornamento email studenti"
    echo "2. Creo le email studenti e i relativi account su GSuite, li esporto in CSV"
    echo "3. Aggiungi i nuovi studenti alle classi, effettua gli spostamenti, toglie i ritirati e invia loro una mail"

    echo "5. Invio email ad ogni coordinatore con NUOVI studenti"
    echo "5231. Invio singola email ad ogni coordinatore con elenco studenti per classe"

    echo "6. Creo le tabelle, importo il personale"
    echo "7. Eseguo script aggiornamento email personale"
    echo "8. Importo personale 'precedente' "
    echo "9. Creo la mail al nuovo personale e lo aggiungo ai gruppi e ai dipartimenti"

    echo "11. Creo le tabelle Cdc e importo i dati da file PDF"
    echo "16. Cancello e ricrea i gruppi dei CdC, poi inserisce TUTTI i membri"
    echo "17. Cancello e ricrea i gruppi dei bienni, poi inserisce TUTTI i membri"

    echo "20. Esci"
}

# Funzione principale
main() {

  while true; do
    show_menu
    read -p "Scegli un'opzione (1-20): " -r choice
        
    case $choice in
      0)
        echo "Creo le tabelle, importo gli studenti"

        local CREATE_TABLE_STUDENTS=0
        local IMPORT_STUDENTS=1
        local CREATE_TABLE_STUDENTS_SIRIO=12
        local IMPORT_STUDENTS_SIRIO=13
        local COPY_STUDENTS_FROM_SIRIO=14
        local COPY_STUDENTS_FROM_GRADUATED=19

        ./gestisciStudenti.sh "$CREATE_TABLE_STUDENTS"
        ./gestisciStudenti.sh "$IMPORT_STUDENTS"
        read -p "Premi per continuare " -r _
        ./gestisciStudenti.sh "$CREATE_TABLE_STUDENTS_SIRIO"
        ./gestisciStudenti.sh "$IMPORT_STUDENTS_SIRIO"
        read -p "Premi per continuare " -r _
        ./gestisciStudenti.sh "$COPY_STUDENTS_FROM_SIRIO"
        ./gestisciStudenti.sh "$COPY_STUDENTS_FROM_GRADUATED"
        read -p "Premi per continuare " -r _
      ;;
      1)
        echo "Genero ed eseguo script aggiornamento email studenti"
        
        local CREATE_SCRIPT_CF_STUDENTS=7
        local MOVE_AND_RUN_SCRIPT_OLD_STUDENTS=10
        local CHECK_STUDENTS_CF=16
        local CHECK_STUDENTS_GSUITE=17

        ./gestisciStudenti.sh "$CREATE_SCRIPT_CF_STUDENTS"
        ./gestisciStudenti.sh "$MOVE_AND_RUN_SCRIPT_OLD_STUDENTS"
        ./gestisciStudenti.sh "$CHECK_STUDENTS_CF"
        ./gestisciStudenti.sh "$CHECK_STUDENTS_GSUITE"
      ;;
      2)
        echo "Creo le email e i relativi account su GSuite, li esporto in CSV"

        local SHOW_NEW_STUDENTS=3
        ./gestisciStudenti.sh "$SHOW_NEW_STUDENTS"

        echo "Premi un tasto per apportare le modifiche"
        read -p "Premi per continuare " -r _
        
        local CREATE_MAIL_STUDENTS=4
        local EXPORT_NEW_STUDENTS=5
        local CREATE_GSUITE_ACCOUNT_STUDENTS=6
        local CREATE_SCRIPT_CF_STUDENTS=7
        
        ./gestisciStudenti.sh "$CREATE_MAIL_STUDENTS"
        ./gestisciStudenti.sh "$SHOW_NEW_STUDENTS"
        ./gestisciStudenti.sh "$EXPORT_NEW_STUDENTS" # Also by years
        ./gestisciStudenti.sh "$CREATE_GSUITE_ACCOUNT_STUDENTS"
        ./gestisciStudenti.sh "$CREATE_SCRIPT_CF_STUDENTS"
      ;;
      3)
        echo "Aggiungi i nuovi studenti alle classi, effettua gli spostamenti, toglie i ritirati e invia loro una mail"

        local SHOW_NEW_STUDENTS=3
        local SHOW_CHANGES_OF_CLASSES=17
        local SHOW_DELETED_STUDENTS=11

        ./gestisciStudenti.sh "$SHOW_NEW_STUDENTS"
        ./gestisciGruppiClasse.sh "$SHOW_CHANGES_OF_CLASSES"
        ./gestisciStudenti.sh "$SHOW_DELETED_STUDENTS"

        echo "Premi un tasto per apportare le modifiche"
        read -p "Premi per continuare " -r _

        local MOVE_STUDENTS_IN_CLASSES=8
        local ADD_NEW_STUDENTS_IN_CLASSES=9
        local REMOVE_DELETED_STUDENTS_FROM_CLASSES=10
        
        ./gestisciGruppiClasse.sh "$ADD_NEW_STUDENTS_IN_CLASSES"
        ./gestisciGruppiClasse.sh "$MOVE_STUDENTS_IN_CLASSES"
        ./gestisciGruppiClasse.sh "$REMOVE_DELETED_STUDENTS_FROM_CLASSES"

        echo "Premi un tasto per inviare la email agli studenti ritirati"
        read -p "Premi per continuare " -r _

        local SHOW_DELETED_STUDENTS=11
        local SEND_MAIL_TO_DELETED_STUDENTS=15

        ./gestisciStudenti.sh "$SHOW_DELETED_STUDENTS"
        ./gestisciStudenti.sh "$SEND_MAIL_TO_DELETED_STUDENTS"
      ;;
      5123)
        echo "5. Invio singola email ad ogni coordinatore con elenco studenti per classe"

        local EXPORT_CLASSES=3
        local SEND_MAIL_TO_SUPERVISORS=6
        
        ./gestisciGruppiClasse.sh "$EXPORT_CLASSES"
        ./gestisciSezioni.sh "$SEND_MAIL_TO_SUPERVISORS"
      ;;
      5)
        echo "5. Invio email ad ogni coordinatore con NUOVI studenti"

        local EXPORT_NEW_STUDENTS_BY_CLASSES=19
        local SEND_MAIL_NEW_STUDENTS_TO_SUPERVISORS=21
        
        ./gestisciGruppiClasse.sh "$EXPORT_NEW_STUDENTS_BY_CLASSES"
        ./gestisciGruppiClasse.sh "$SEND_MAIL_NEW_STUDENTS_TO_SUPERVISORS"
      ;;
      6)
        echo "Creo la tabella, importo il personale"

        local CREATE_TABLE_EMPLOYEES=1
        local IMPORT_EMPLOYEES=2

        ./gestisciPersonale.sh "$CREATE_TABLE_EMPLOYEES"
        ./gestisciPersonale.sh "$IMPORT_EMPLOYEES"
        read -p "Premi per continuare " -r _
      ;;
      7)
        echo "Eseguo lo script di inserimento email"
        local CREATE_SCRIPT_CF_EMPLOYEES=12
        local MOVE_SCRIPT_OLD_EMPLOYEES=17
        
        ./gestisciPersonale.sh "$CREATE_SCRIPT_CF_EMPLOYEES"
        ./gestisciPersonale.sh "$MOVE_SCRIPT_OLD_EMPLOYEES"
      ;;
      8)
        echo "Importo personale 'precedente' "
        local SHOW_EMPLOYEES_TO_IMPORT=7
        local IMPORT_OLD_EMPLOYEES=8
        local CHECK_EMPLOYEES=19
        
        ./gestisciPersonale.sh "$SHOW_EMPLOYEES_TO_IMPORT"
        read -p "Premi per continuare " -r _

        ./gestisciPersonale.sh "$IMPORT_OLD_EMPLOYEES"
        ./gestisciPersonale.sh "$CHECK_EMPLOYEES"
      ;;
      9)
        echo "Creo la mail al nuovo personale e lo aggiungo ai gruppi e ai dipartimenti"
        local SHOW_NEW_TEACHER=3
        local CREATE_MAIL_NEW_TEACHER=4
        local CREATE_MAIL_NEW_ATA=5
        local CREATE_NEW_ACCOUNT_ON_GSUITE=9
        local EXPORT_AS_CSV=6
        local CREATE_SCRIPT_CF=12
        local ADD_NEW_EMPLOYEES_TO_GROUPS=4
        local ADD_NEW_EMPLOYEES_TO_DEPART=7
        local SEND_MAIL_TO_NEW_EMPLOYEES=11

        echo "Nuovo personale (email da creare):"
        ./gestisciPersonale.sh "$SHOW_NEW_TEACHER"

        echo "Premi un tasto per proseguire con la creazione degli account "
        read -p "Premi per continuare " -r _

        echo "creo email docenti"
        ./gestisciPersonale.sh "$CREATE_MAIL_NEW_TEACHER"
        echo "creo email ata"
        ./gestisciPersonale.sh "$CREATE_MAIL_NEW_ATA"

        echo "Nuovo personale (con email creata):"
        ./gestisciPersonale.sh "$SHOW_NEW_TEACHER"

        echo "Premi un tasto per creare gli account su GSuite "
        read -p "Premi per continuare " -r _

        echo "creo account"
        ./gestisciPersonale.sh "$CREATE_NEW_ACCOUNT_ON_GSUITE"
        echo "export"
        ./gestisciPersonale.sh "$EXPORT_AS_CSV"
        echo "creo script.sh"
        ./gestisciPersonale.sh "$CREATE_SCRIPT_CF"

        echo "Premi un tasto per aggiungere gli account a gruppi e dipartimenti"
        read -p "Premi per continuare " -r _

        echo "aggiungo a gruppi"
        ./gestisciGruppiGSuiteDocenti.sh "$ADD_NEW_EMPLOYEES_TO_GROUPS"
        echo "aggiungo ai dipartimenti"
        ./gestisciDipartimenti.sh "$ADD_NEW_EMPLOYEES_TO_DEPART"

        echo "Premi un tasto per inviare la mail di creazione account al nuovo personale"
        read -p "Premi per continuare " -r _

        echo "invio email"
        ./gestisciPersonale.sh "$SEND_MAIL_TO_NEW_EMPLOYEES"
      ;;
      11)
        echo "11. Creo le tabelle Cdc e importo i dati da file PDF"

        local CREATE_TABLE_CDC=0
        local CREATE_AND_FILL_CSV_FROM_PDF=1
        local IMPORT_CDC_AND_NORMALIZE_DATA=2
        local EXPORT_CDC_AS_CSV=6

        echo "cancello e ricreo tabella Cdc"
        ./gestisciCdC.sh "$CREATE_TABLE_CDC"
        echo "creo csv da pdf"
        ./gestisciCdC.sh "$CREATE_AND_FILL_CSV_FROM_PDF"
        echo "importo cdc da csv e normalizzo dati"
        ./gestisciCdC.sh "$IMPORT_CDC_AND_NORMALIZE_DATA"
        echo "esporto cdc in csv"
        ./gestisciCdC.sh "$EXPORT_CDC_AS_CSV"
      ;;
      16)
        echo "16. Cancello e ricrea i gruppi dei CdC, poi inserisce TUTTI i membri"

        local DELETE_GROUP_CDC=5
        local CREATE_GROUP_CDC=4
        local ADD_ALL_EMPLOYEES_TO_CDC=7

        echo "Premi un tasto per cancellare e ricreare i gruppi dei CdC"
        read -p "Premi per continuare " -r _
        ./gestisciCdC.sh "$DELETE_GROUP_CDC"
        ./gestisciCdC.sh "$CREATE_GROUP_CDC"

        echo "Premi un tasto per inserire TUTTI i membri nei gruppi dei CdC"
        read -p "Premi per continuare " -r _
        ./gestisciCdC.sh "$ADD_ALL_EMPLOYEES_TO_CDC"
      ;;
      17)
        echo "17. Cancello e ricrea i gruppi dei bienni, poi inserisce TUTTI i membri"

        local DELETE_TWO_YEAR_CYCLE_GROUP=11
        local CREATE_TWO_YEAR_CYCLE_GROUP=12
        local ADD_ALL_EMPLOYEES_TO_TWO_YEAR_CYCLE_GROUP=13

        echo "Premi un tasto per cancellare e ricreare i gruppi dei bienni"
        read -p "Premi per continuare " -r _
        ./gestisciCdC.sh "$DELETE_TWO_YEAR_CYCLE_GROUP"
        ./gestisciCdC.sh "$CREATE_TWO_YEAR_CYCLE_GROUP"

        echo "Premi un tasto per inserire TUTTI i membri nei gruppi dei bienni"
        read -p "Premi per continuare " -r _
        ./gestisciCdC.sh "$ADD_ALL_EMPLOYEES_TO_TWO_YEAR_CYCLE_GROUP"
      ;;
      20)
        echo "Arrivederci!"
        exit 0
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

showConfig() {
  if log::level_is_active "CONFIG"; then
    log::_write_log "CONFIG" "Checking config - $(date --date='today' '+%Y-%m-%d %H:%M:%S')"
    log::_write_log "CONFIG" "-----------------------------------------"
    log::_write_log "CONFIG" "Current date: $CURRENT_DATE"
    log::_write_log "CONFIG" "Tabella studenti diurno: $TABELLA_STUDENTI"
    log::_write_log "CONFIG" "Tabella studenti precedente per confronto: $TABELLA_STUDENTI_PRECEDENTE"
    log::_write_log "CONFIG" "Tabella sezioni: $TABELLA_SEZIONI"
    log::_write_log "CONFIG" "Inizio periodo (compreso): $PERIODO_STUDENTI_DA" 
    log::_write_log "CONFIG" "Fine periodo (compreso): $PERIODO_STUDENTI_A"
    log::_write_log "CONFIG" "Cartella di esportazione: $EXPORT_DIR_DATE"
    log::_write_log "CONFIG" "-----------------------------------------"
    read -p "Premi Invio per continuare..." -r _
  fi
}

# Show config vars
showConfig

# Avvia la funzione principale
main

