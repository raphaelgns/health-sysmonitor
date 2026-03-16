#!/bin/bash

###############################################
#       SISTEMA DE MONITORAMENTO              #
#                                             #
#                                             #
#  Author: Raphael Goncalves                  #
#                                             #
###############################################

set -euo pipefail

# CONFIGURAÇÃO

DIR_SCRIPT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIR_LOG="${DIR_SCRIPT}/logs"
LOG_FILE="${DIR_LOG}/health_$(date +%Y-%m).log"
REPORT_FILE="${DIR_LOG}/last_report.txt"



#  THRESHOLDS %

CPU_THRESHOLD=80
RAM_THRESHOLD=85
DISK_THRESHOLD=85

LOG_MAXSIZE_MB=50
LOG_MAXDAYS=30
CLEAN_TMP_DAYS==7

AUTO_CLEAN=true

# CORES

if [ -t 1];then
	RED='\033[0;31m'; YELLOW='\033[0;33m'; GREEN='\033[0;32m';
	CYAN='\033[0;36m'; BOLD='\033[1m'; RESET='\033[0m'
else
	RED=''; YELLOW=''; GREEN=''; CYAN=''; BOLD=''; RESET=''
fi

# UTILTÁRIOS
log(){
	local level=$1; shift
	local msg="$*"
	local ts; ts=$(date '+%Y-%m-%d %H:%M:%S')
	echo "${ts} [${level}] ${msg}" >> "$LOG_FILE"
}


header(){
	echo -e "${BOLD}${CYAN}"
	echo "==========================================="
	echo "|						|"
	echo "|	        SYSTEM HEALTH MONITOR		|"
	echo "|						|"
	printf "| %-52s||\n" "$(date '+%Y-%m-%d %H:%M:%S')"	
	echo "|						|"
	echo "==========================================="
	echo -e "${RESET}"
}

status_icon(){
	local value="$1" threshold="$2"
	if ((value >= threshold )); then echo -e "${RED} CRÍTICO${RESET}"
	elif ((value >= threshold - 15 )); then echo -e "${YELLOW} ATENÇÃO${RESET}"
	else echo -e "${GREEN} OK${RESET}"
	fi
}


# COLETA DE MÉTRICA

get_cpu_usage(){
	local cpu1 cpu2 
	read -r _ user1 nice1 sys1 idle1 iowait1 _ _ _ _
	< /proc/stat
	sleep 1
	read -r _ user2 nice2 sys2 idle2 iowait2 _ _ _ _ 
	< /proc/stat

	local active1=$(( user1 + nice1 + sys1 ))
	local active2=$(( user2 + nice2 + sys2 ))
	local total1=$(( active1 + idle1 + iowait1 ))
	local total2=$(( active2 + idle2 + iowait2 ))
	local delta_active=$(( active2 - active1 ))
	local delta_total=$(( total2 - total1 ))

	if (( delta_total == 0 )); then echo 0; return; fi
	echo $(( delta_active * 100 / delta_total ))
}

get_ram_info(){
	local total used free available buffers cached
	while IFS=: read -r key val; do
		val=${val//[^0-9]/}  
		case "$key" in
			MemTotal) total=$val ;;
			MemAvailable) available=$val ;;
			Buffers) buffers=$val ;;
			Cached) cached=$val ;;
		esac
	done < /proc/meminfo
