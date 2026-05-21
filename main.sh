#!/bin/bash

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m'
BOLD='\033[1m'

SERI_NUMBER=$(date +"%Y%m%d%H%M%S")$((RANDOM % 1000))
BACKUP_DIR="./backup${SERI_NUMBER}"
RETENTION_DAYS=7
LOG_FILE="/tmp/mariadb_manager.log"

mkdir -p "$BACKUP_DIR"

animation_loading() {
    local msg="$1"
    local chars="/-\\|"
    for i in {1..30}; do
        echo -ne "\r${CYAN}$msg ${chars:i%4:1}${NC}"
        sleep 0.05
    done
    echo -ne "\r\033[K"
}

show_banner() {
    clear
    echo -e "${CYAN}╔══════════════════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║${NC}     ${BOLD}${MAGENTA}M A R I A D B   B A C K U P   M A N A G E R${NC}          ${CYAN}║${NC}"
    echo -e "${CYAN}║${NC}                                                          ${CYAN}║${NC}"
    echo -e "${CYAN}║${NC}          ${YELLOW}Created by: RULZX${NC}                         ${CYAN}║${NC}"
    echo -e "${CYAN}║${NC}          ${GREEN}Version: 2.0 | MIT License${NC}               ${CYAN}║${NC}"
    echo -e "${CYAN}╚══════════════════════════════════════════════════════════╝${NC}"
    echo ""
}

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" >> $LOG_FILE
}

show_menu() {
    show_banner
    echo -e "${BOLD}${BLUE}┌────────────────────────────────────────────────────┐${NC}"
    echo -e "${BOLD}${BLUE}│                 M A I N   M E N U                    │${NC}"
    echo -e "${BOLD}${BLUE}└────────────────────────────────────────────────────┘${NC}"
    echo ""
    echo -e "  ${GREEN}[>]${NC} ${CYAN}1${NC}. Backup All Databases"
    echo -e "  ${GREEN}[>]${NC} ${CYAN}2${NC}. Restore Database"
    echo -e "  ${GREEN}[>]${NC} ${CYAN}3${NC}. List Backups"
    echo -e "  ${GREEN}[>]${NC} ${CYAN}4${NC}. Show Current Databases"
    echo -e "  ${GREEN}[>]${NC} ${CYAN}5${NC}. Delete Old Backups"
    echo -e "  ${GREEN}[>]${NC} ${CYAN}6${NC}. Backup Info"
    echo -e "  ${GREEN}[>]${NC} ${RED}0${NC}. Exit"
    echo ""
    echo -e "${BLUE}════════════════════════════════════════════════════════${NC}"
}

typing_effect() {
    local text="$1"
    local delay=0.03
    for ((i=0; i<${#text}; i++)); do
        echo -n "${text:$i:1}"
        sleep $delay
    done
    echo
}

backup_database() {
    echo -e "\n${BOLD}${YELLOW}═══════ BACKUP DATABASE ═══════${NC}\n"
    
    local NEW_SERI=$(date +"%Y%m%d%H%M%S")$((RANDOM % 1000))
    local NEW_BACKUP_DIR="./backup${NEW_SERI}"
    mkdir -p "$NEW_BACKUP_DIR"
    
    BACKUP_FILE="$NEW_BACKUP_DIR/mariadb_full_backup_${NEW_SERI}.sql.gz"
    
    echo -e "${CYAN}[+] Backup directory: ${YELLOW}$NEW_BACKUP_DIR${NC}"
    echo -e "${CYAN}[+] Backup file: ${YELLOW}$(basename $BACKUP_FILE)${NC}\n"
    
    animation_loading "Processing backup"
    
    mysqldump --all-databases --single-transaction --routines --triggers --events 2>/dev/null | gzip > "$BACKUP_FILE"
    
    if [ ${PIPESTATUS[0]} -eq 0 ]; then
        SIZE=$(du -h "$BACKUP_FILE" | cut -f1)
        echo -e "\n${GREEN}[V] BACKUP SUCCESSFUL [V]${NC}"
        echo -e "${GREEN}[+] Location: ${YELLOW}$NEW_BACKUP_DIR${NC}"
        echo -e "${GREEN}[+] File: ${YELLOW}$(basename $BACKUP_FILE)${NC}"
        echo -e "${GREEN}[+] Size: ${YELLOW}$SIZE${NC}"
        echo -e "${GREEN}[+] Serial: ${YELLOW}$NEW_SERI${NC}"
        echo -e "${GREEN}[+] Time: ${YELLOW}$(date '+%Y-%m-%d %H:%M:%S')${NC}"
        log "Backup successful: $NEW_BACKUP_DIR/$(basename $BACKUP_FILE) ($SIZE)"
        
        echo -e "\n${BLUE}[*] Backed up databases:${NC}"
        mysql -e "SHOW DATABASES;" 2>/dev/null | tail -n +2 | while read db; do
            echo -e "  ${GREEN}[+]${NC} $db"
        done
        
        find ./backup* -name "mariadb_full_backup_*.sql.gz" -type f -mtime +$RETENTION_DAYS -exec rm -f {} \; 2>/dev/null
        find ./backup* -type d -empty -delete 2>/dev/null
    else
        echo -e "\n${RED}[X] BACKUP FAILED [X]${NC}"
        log "Backup failed!"
        rmdir "$NEW_BACKUP_DIR" 2>/dev/null
    fi
    
    echo ""
    echo -ne "${CYAN}[ENTER] to return to menu...${NC}"
    read
}

restore_database() {
    echo -e "\n${BOLD}${RED}═══════ RESTORE DATABASE ═══════${NC}\n"
    
    local BACKUP_DIRS=($(find . -maxdepth 1 -type d -name "backup*" 2>/dev/null | sort))
    
    if [ ${#BACKUP_DIRS[@]} -eq 0 ]; then
        echo -e "${RED}[X] No backup directories found!${NC}"
        echo -e "\n${CYAN}[ENTER] to return to menu...${NC}"
        read
        return
    fi
    
    echo -e "${BOLD}${BLUE}[*] AVAILABLE BACKUP DIRECTORIES:${NC}\n"
    for i in "${!BACKUP_DIRS[@]}"; do
        local DIR_NAME=$(basename "${BACKUP_DIRS[$i]}")
        local SERI=${DIR_NAME#backup}
        local FILES_COUNT=$(ls -1 "${BACKUP_DIRS[$i]}"/*.sql.gz 2>/dev/null | wc -l)
        echo -e "  ${GREEN}[$((i+1))]${NC} ${YELLOW}$DIR_NAME${NC} - ${CYAN}$FILES_COUNT backup file(s)${NC}"
    done
    
    echo ""
    read -p "Select backup directory [1-${#BACKUP_DIRS[@]}]: " DIR_CHOICE
    
    if ! [[ "$DIR_CHOICE" =~ ^[0-9]+$ ]] || [ "$DIR_CHOICE" -lt 1 ] || [ "$DIR_CHOICE" -gt ${#BACKUP_DIRS[@]} ]; then
        echo -e "${RED}[X] Invalid choice!${NC}"
        echo -e "\n${CYAN}[ENTER] to return to menu...${NC}"
        read
        return
    fi
    
    local SELECTED_DIR="${BACKUP_DIRS[$((DIR_CHOICE-1))]}"
    local BACKUP_FILES=($(ls -t "$SELECTED_DIR"/mariadb_full_backup_*.sql.gz 2>/dev/null))
    
    if [ ${#BACKUP_FILES[@]} -eq 0 ]; then
        echo -e "${RED}[X] No backup files found in that directory!${NC}"
        echo -e "\n${CYAN}[ENTER] to return to menu...${NC}"
        read
        return
    fi
    
    echo -e "\n${BOLD}${BLUE}[*] BACKUP FILES:${NC}\n"
    for i in "${!BACKUP_FILES[@]}"; do
        local FILE_NAME=$(basename "${BACKUP_FILES[$i]}")
        local FILE_SIZE=$(du -h "${BACKUP_FILES[$i]}" | cut -f1)
        echo -e "  ${GREEN}[$((i+1))]${NC} ${YELLOW}$FILE_NAME${NC} ${CYAN}($FILE_SIZE)${NC}"
    done
    
    echo ""
    read -p "Select backup file [1-${#BACKUP_FILES[@]}]: " FILE_CHOICE
    
    if ! [[ "$FILE_CHOICE" =~ ^[0-9]+$ ]] || [ "$FILE_CHOICE" -lt 1 ] || [ "$FILE_CHOICE" -gt ${#BACKUP_FILES[@]} ]; then
        echo -e "${RED}[X] Invalid choice!${NC}"
        echo -e "\n${CYAN}[ENTER] to return to menu...${NC}"
        read
        return
    fi
    
    local SELECTED_FILE="${BACKUP_FILES[$((FILE_CHOICE-1))]}"
    
    echo -e "\n${RED}[!] WARNING [!]${NC}"
    echo -e "${RED}This will DELETE all current databases!${NC}"
    echo -e "${YELLOW}Backup file: $(basename $SELECTED_FILE)${NC}"
    echo ""
    read -p "Type 'RESTORE' to continue: " CONFIRM
    
    if [ "$CONFIRM" != "RESTORE" ]; then
        echo -e "${YELLOW}[!] Restore cancelled.${NC}"
        echo -e "\n${CYAN}[ENTER] to return to menu...${NC}"
        read
        return
    fi
    
    animation_loading "Processing restore"
    
    local PRE_RESTORE_BACKUP="./backup_before_restore_$(date +"%Y%m%d_%H%M%S").sql.gz"
    mysqldump --all-databases --single-transaction 2>/dev/null | gzip > "$PRE_RESTORE_BACKUP"
    
    gunzip < "$SELECTED_FILE" | mysql 2>/dev/null
    
    if [ $? -eq 0 ]; then
        typing_effect "${GREEN}[V] RESTORE SUCCESSFUL [V]${NC}" 2>/dev/null
        echo -e "${GREEN}[+] Restored backup: ${YELLOW}$(basename $SELECTED_FILE)${NC}"
        echo -e "${GREEN}[+] Safety backup: ${YELLOW}$(basename $PRE_RESTORE_BACKUP)${NC}"
        echo -e "${GREEN}[+] Restore time: ${YELLOW}$(date '+%Y-%m-%d %H:%M:%S')${NC}"
        log "Restore successful: $SELECTED_FILE"
        
        echo -e "\n${BLUE}[*] Databases after restore:${NC}"
        mysql -e "SHOW DATABASES;" 2>/dev/null | tail -n +2 | while read db; do
            echo -e "  ${GREEN}[+]${NC} $db"
        done
    else
        echo -e "\n${RED}[X] RESTORE FAILED [X]${NC}"
        log "Restore failed: $SELECTED_FILE"
        
        echo -e "\n${YELLOW}[?] Restore safety backup? (y/n): ${NC}"
        read RESTORE_SAFE
        if [ "$RESTORE_SAFE" == "y" ]; then
            animation_loading "Restoring safety backup"
            gunzip < "$PRE_RESTORE_BACKUP" | mysql 2>/dev/null
            echo -e "\n${GREEN}[V] Safety backup restored successfully${NC}"
        fi
    fi
    
    echo ""
    echo -ne "${CYAN}[ENTER] to return to menu...${NC}"
    read
}

list_backup() {
    echo -e "\n${BOLD}${BLUE}═══════ ALL BACKUPS LIST ═══════${NC}\n"
    
    local ALL_BACKUPS=$(find . -type f -name "mariadb_full_backup_*.sql.gz" 2>/dev/null | sort -r)
    
    if [ -z "$ALL_BACKUPS" ]; then
        echo -e "${RED}[X] No backups found!${NC}"
    else
        local COUNT=0
        
        echo "$ALL_BACKUPS" | while read file; do
            COUNT=$((COUNT + 1))
            local FILE_NAME=$(basename "$file")
            local SERI=$(echo "$FILE_NAME" | sed 's/mariadb_full_backup_\(.*\)\.sql\.gz/\1/')
            local FILE_SIZE=$(du -h "$file" | cut -f1)
            local DIR_PATH=$(dirname "$file")
            
            echo -e "${GREEN}[+] Backup #$COUNT${NC}"
            echo -e "    Directory: ${YELLOW}$DIR_PATH${NC}"
            echo -e "    File: ${CYAN}$FILE_NAME${NC}"
            echo -e "    Serial: ${MAGENTA}$SERI${NC}"
            echo -e "    Size: ${GREEN}$FILE_SIZE${NC}"
            echo -e "    Time: ${BLUE}$(echo $SERI | sed 's/\(....\)\(..\)\(..\)\(..\)\(..\)\(..\)/\1-\2-\3 \4:\5:\6/')${NC}"
            echo ""
        done
    fi
    
    local BACKUP_COUNT=$(find . -type f -name "mariadb_full_backup_*.sql.gz" 2>/dev/null | wc -l)
    echo -e "${CYAN}[*] Total backups: ${GREEN}$BACKUP_COUNT file(s)${NC}"
    
    echo ""
    echo -ne "${CYAN}[ENTER] to return to menu...${NC}"
    read
}

show_databases() {
    echo -e "\n${BOLD}${BLUE}═══════ CURRENT DATABASES ═══════${NC}\n"
    
    animation_loading "Loading database data"
    
    local DB_COUNT=$(mysql -e "SHOW DATABASES;" 2>/dev/null | tail -n +2 | wc -l)
    echo -e "${GREEN}[V] Total databases: ${BOLD}$DB_COUNT${NC}\n"
    
    echo -e "${BOLD}${YELLOW}[*] DATABASE LIST:${NC}"
    mysql -e "SHOW DATABASES;" 2>/dev/null | tail -n +2 | while read db; do
        local DB_SIZE=$(mysql -e "SELECT ROUND(SUM(data_length + index_length) / 1024 / 1024, 2) FROM information_schema.tables WHERE table_schema='$db'" 2>/dev/null | tail -1)
        if [ -z "$DB_SIZE" ] || [ "$DB_SIZE" == "NULL" ]; then
            DB_SIZE="0.00"
        fi
        printf "  ${GREEN}[+]${NC} %-20s ${CYAN}%8s MB${NC}\n" "$db" "$DB_SIZE"
    done
    
    echo ""
    echo -ne "${CYAN}[ENTER] to return to menu...${NC}"
    read
}

delete_old_backup() {
    echo -e "\n${BOLD}${YELLOW}═══════ DELETE OLD BACKUPS ═══════${NC}\n"
    
    local OLD_FILES=$(find . -type f -name "mariadb_full_backup_*.sql.gz" -mtime +$RETENTION_DAYS 2>/dev/null)
    
    if [ -z "$OLD_FILES" ]; then
        echo -e "${GREEN}[V] No backups older than $RETENTION_DAYS days${NC}"
    else
        local COUNT=0
        echo -e "${RED}[!] The following backups will be deleted:${NC}\n"
        
        echo "$OLD_FILES" | while read file; do
            COUNT=$((COUNT + 1))
            local FILE_SIZE=$(du -h "$file" | cut -f1)
            echo -e "  ${RED}[X]${NC} $(basename $file) ${CYAN}($FILE_SIZE)${NC}"
        done
        
        echo ""
        read -p "Confirm deletion? (y/n): " CONFIRM
        
        if [ "$CONFIRM" == "y" ]; then
            echo "$OLD_FILES" | while read file; do
                rm -f "$file"
                echo -e "  ${GREEN}[V]${NC} Deleted: $(basename $file)"
                log "Deleted old backup: $(basename $file)"
            done
            echo -e "\n${GREEN}[V] Successfully deleted old backups${NC}"
            
            find . -type d -name "backup*" -empty -delete 2>/dev/null
        else
            echo -e "${YELLOW}[!] Cancelled${NC}"
        fi
    fi
    
    echo ""
    echo -ne "${CYAN}[ENTER] to return to menu...${NC}"
    read
}

backup_info() {
    echo -e "\n${BOLD}${BLUE}═══════ BACKUP INFO ═══════${NC}\n"
    
    local TOTAL_BACKUPS=$(find . -type f -name "mariadb_full_backup_*.sql.gz" 2>/dev/null | wc -l)
    local TOTAL_SIZE=$(find . -type f -name "mariadb_full_backup_*.sql.gz" -exec du -b {} + 2>/dev/null | awk '{sum+=$1} END {printf "%.2f MB", sum/1024/1024}')
    local BACKUP_DIRS=$(find . -maxdepth 1 -type d -name "backup*" 2>/dev/null | wc -l)
    
    echo -e "${CYAN}[*] BACKUP STATISTICS${NC}"
    echo -e "${CYAN}    Total backup files  : ${GREEN}$TOTAL_BACKUPS${NC}"
    echo -e "${CYAN}    Total backup size   : ${GREEN}${TOTAL_SIZE:-0 MB}${NC}"
    echo -e "${CYAN}    Total directories   : ${GREEN}$BACKUP_DIRS${NC}"
    echo -e "${CYAN}    Backup retention    : ${GREEN}$RETENTION_DAYS days${NC}"
    
    echo -e "\n${YELLOW}[*] BACKUP LOCATIONS:${NC}"
    find . -maxdepth 1 -type d -name "backup*" 2>/dev/null | while read dir; do
        local FILE_COUNT=$(ls -1 "$dir"/*.sql.gz 2>/dev/null | wc -l)
        local DIR_SIZE=$(du -sh "$dir" 2>/dev/null | cut -f1)
        echo -e "  ${GREEN}[+]${NC} $(basename $dir) - ${CYAN}$FILE_COUNT file(s)${NC} ${BLUE}($DIR_SIZE)${NC}"
    done
    
    local FREE_SPACE=$(df -h . | tail -1 | awk '{print $4}')
    echo -e "\n${CYAN}[+] Available disk space: ${GREEN}$FREE_SPACE${NC}"
    
    echo ""
    echo -ne "${CYAN}[ENTER] to return to menu...${NC}"
    read
}

main() {
    if ! mysql -e "SELECT 1" &>/dev/null; then
        echo -e "${RED}[X] Failed to connect to MariaDB!${NC}"
        exit 1
    fi
    
    while true; do
        show_menu
        echo -ne "${BOLD}${GREEN}[>] Select menu [0-6] : ${NC}"
        read MENU_CHOICE
        
        case $MENU_CHOICE in
            1) backup_database ;;
            2) restore_database ;;
            3) list_backup ;;
            4) show_databases ;;
            5) delete_old_backup ;;
            6) backup_info ;;
            0) 
                typing_effect "${GREEN}[V] Thank you for using this script!${NC}" 2>/dev/null
                echo -e "${CYAN}[+] Created with love by RULZX [+}${NC}"
                log "Script terminated"
                exit 0
                ;;
            *)
                echo -e "\n${RED}[X] Invalid choice!${NC}"
                sleep 1
                ;;
        esac
    done
}

trap 'echo -e "\n${RED}[!] Script terminated!${NC}"; exit 0' INT

main
