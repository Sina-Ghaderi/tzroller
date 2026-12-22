#!/system/bin/sh

TZ_WORK=${TMPDIR}/tzroller
TZ_EXTRACTED=${TZ_WORK}/tz_extracted
TZ_SETUP=${TZ_WORK}/tz_setup
TZ_COMPILED=${TZ_WORK}/tz_compiled
ZONEINFO_DIR=${TZ_WORK}/zoneinfo_dir
DATA_DIR=${MODPATH}/data

TZ_URL="https://data.iana.org/time-zones"
ICU_URL="https://raw.githubusercontent.com/unicode-org/icu-data/main/tzdata/icunew"
# timezone resources ICU (and so java.time and android.icu) loads from the APEX
ICU_FILES="zoneinfo64.res metaZones.res timezoneTypes.res windowsZones.res"
TZ_VERSION=
TZ_FILES=
EXEC_ZIC=

# Data files that upstream builds by default, plus factory.
# "backward" must be compiled too: besides links it can hold real zones
# (CST6CDT, EST5EDT, MST7MDT and PST8PDT since tzdata 2026d)
TZ_NAMES="africa antarctica asia australasia europe northamerica southamerica etcetera factory backward"

APEX_ETC="/apex/com.android.tzdata/etc"
SYST_TZDIR="/system/usr/share/zoneinfo"


apex_has() {
    [ -n "$(find "${APEX_ETC}" -type f -name "$1" 2>/dev/null)" ]
}


check_android_version () {
    ui_print "Android $(getprop ro.build.version.release), api/sdk level: $API"
    [ "$API" -ge 23 ] || abort "Error: only Android 6 and above are supported"

    # Android 10+ reads tzdata from the APEX, post-fs-data.sh mounts over it
    if [ "$API" -ge 29 ] && ! apex_has tzdata; then
        abort "Error: no tzdata found in ${APEX_ETC}"
    fi
}


tz_version() {
    ui_print "Getting latest version of tzdata ... "
    if [ -z "${TZ_VERSION}" ]; then
        TZ_VERSION=$(wget -q -O - "${TZ_URL}/" | grep -o 'tzdb-[0-9]\{4\}[a-z]' | cut -d- -f2 | sort -u | tail -n1)
        [ -n "${TZ_VERSION}" ] || abort "Error: failed to get tzdata version from data.iana.org"
    fi
    ui_print "Found tzdata version: ${TZ_VERSION}"
}


tz_download() {
    ui_print "Downloading tzdata${TZ_VERSION}.tar.gz ... "
    mkdir -p "${TZ_EXTRACTED}"
    wget -q -O "${TZ_WORK}/tzdata.tar.gz" "${TZ_URL}/releases/tzdata${TZ_VERSION}.tar.gz" \
        || abort "Error: failed to download tzdata database from data.iana.org"
    tar xzf "${TZ_WORK}/tzdata.tar.gz" -C "${TZ_EXTRACTED}" \
        || abort "Error: failed to extract tzdata database"
}


tz_check_files() {
    ui_print "Checking timezone files ... "
    for name in ${TZ_NAMES}; do
        [ -s "${TZ_EXTRACTED}/${name}" ] || abort "Error: ${name} is missing from tzdata"
        TZ_FILES="${TZ_FILES} ${TZ_EXTRACTED}/${name}"
    done
}


tz_setup_file() {
    ui_print "Generating timezone setup files ... "
    {
        # "Link <zone> <alias>", links to other links resolved to the real zone
        awk '$1 == "Link" { target[$3] = $2 }
             END {
                 for (name in target) {
                     zone = target[name]
                     while (zone in target) zone = target[zone]
                     print "Link", zone, name
                 }
             }' ${TZ_FILES}
        # followed by every zone and alias name
        awk '$1 == "Zone" { print $2 } $1 == "Link" { print $3 }' ${TZ_FILES} | LC_ALL=C sort -u
    } > "${TZ_SETUP}"
    [ -s "${TZ_SETUP}" ] || abort "Error: failed to setup timezone files"
}


set_binaries () {
    ui_print "Setting up binaries ... "
    case $ARCH in
    arm|arm64|x86|x64) EXEC_ZIC=$MODPATH/bin/zic-${ARCH} ;;
    *) abort "Error: unsupported system arch: ${ARCH}" ;;
    esac

    chmod u+x "$EXEC_ZIC" || abort "Error: cannot chmod $EXEC_ZIC"
    "$EXEC_ZIC" --version >/dev/null 2>&1 || abort "Error: $EXEC_ZIC cannot run on this device"
}


tz_compile() {
    ui_print "Compiling timezones ... "
    mkdir -p "${TZ_COMPILED}"
    # all files in one run, so links resolve no matter which file has the target
    # -b fat: Android's parsers need explicit transitions, recent zic omits them by default
    "$EXEC_ZIC" -b fat -d "${TZ_COMPILED}" ${TZ_FILES} || abort "Error: failed to compile timezone files"
}


tz_compactor() {
    ui_print "Running ZoneCompactor for tzdata ... "
    mkdir -p "${ZONEINFO_DIR}"
    dalvikvm -cp "${MODPATH}/bin/ZoneCompactor.dex" ZoneCompactor \
        "${TZ_SETUP}" "${TZ_COMPILED}" "${TZ_EXTRACTED}/zone.tab" "${ZONEINFO_DIR}" "${TZ_VERSION}" \
        && [ -s "${ZONEINFO_DIR}/tzdata" ] || abort "Error: failed to compact timezone files"
}


tz_install() {
    ui_print "Installing tzdata ..."
    mkdir -p "${MODPATH}${SYST_TZDIR}" "${DATA_DIR}"
    cp "${ZONEINFO_DIR}/tzdata" "${MODPATH}${SYST_TZDIR}/" || abort "Error: failed to update tzdata files"
    cp "${ZONEINFO_DIR}/tzdata" "${DATA_DIR}/" || abort "Error: failed to update tzdata files"
}


# ICU data is published separately and can lag behind IANA, so a failure
# here keeps the tzdata update and only warns
icu_install() {
    if ! apex_has zoneinfo64.res; then
        ui_print "! ICU data not updated: only supported on Android 11 and above"
        ui_print "! java.time and android.icu keep the old rules"
        return
    fi

    ui_print "Downloading ICU data ${TZ_VERSION} ..."
    for name in ${ICU_FILES}; do
        if ! wget -q -O "${DATA_DIR}/${name}" "${ICU_URL}/${TZ_VERSION}/44/le/${name}" \
            || [ ! -s "${DATA_DIR}/${name}" ]; then
            # all four files or none, never a mix of versions
            for n in ${ICU_FILES}; do rm -f "${DATA_DIR}/${n}"; done
            ui_print "! ICU data not updated: could not download ${name}"
            ui_print "! java.time and android.icu keep the old rules, reinstall later"
            return
        fi
    done
}


check_android_version
tz_version
tz_download
tz_check_files
tz_setup_file
set_binaries
tz_compile
tz_compactor
tz_install
icu_install

set_perm_recursive "${DATA_DIR}" 0 0 0755 0644

# build tools are not needed after installation
rm -rf "${MODPATH}/bin" "${TZ_WORK}"
