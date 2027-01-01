#!/usr/bin/env bash
# Shared helpers for the tor-bitcoin scripts in this directory.

die() {
   printf 'ERROR: %s\n' "$*" >&2
   exit 1
}

warn() {
   printf 'WARNING: %s\n' "$*" >&2
}

info() {
   printf '==> %s\n' "$*"
}

need_root() {
   if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
      die "Run this script with sudo (as root)."
   fi
}

require_commands() {
   local c
   for c in "$@"; do
      command -v "$c" >/dev/null 2>&1 || die "Required command not found: $c"
   done
}

require_debian_systemd() {
   command -v apt-get >/dev/null 2>&1 || die "This script targets Debian/Ubuntu (apt-get not found)."
   command -v systemctl >/dev/null 2>&1 || die "This script requires systemd (systemctl not found)."
}

validate_user() {
   local user="$1"
   [[ -n "$user" ]] || die "No Bitcoin user specified. Use --user <name>."
   id "$user" >/dev/null 2>&1 || die "User does not exist: $user"
   if [[ "$user" == "root" ]]; then
      warn "Running Bitcoin Core as root is not recommended."
   fi
}

bitcoin_home() {
   getent passwd "$1" | cut -d: -f6
}

backup_file() {
   local f="$1" b
   [[ -e "$f" ]] || return 0
   b="${f}.bak-$(date +%Y%m%d-%H%M%S)-$$"
   cp -p -- "$f" "$b" || die "Could not back up $f"
   printf '%s\n' "$b"
}

ensure_bitcoin_conf_file() {
   local conf="$1" user="$2" dir group
   dir="$(dirname -- "$conf")"
   group="$(id -gn "$user")"
   if [[ ! -d "$dir" ]]; then
      install -d -o "$user" -g "$group" -m 700 -- "$dir"
   fi
   if [[ ! -e "$conf" ]]; then
      install -o "$user" -g "$group" -m 600 /dev/null "$conf"
   fi
}

# Remove a marked block from src, writing the result to dst.
remove_block() {
   local src="$1" dst="$2" begin="$3" end="$4"
   awk -v begin="$begin" -v end="$end" '
      $0 == begin { skip = 1; next }
      skip && $0 == end { skip = 0; next }
      !skip { print }
   ' "$src" > "$dst"
}

# Remove all active "key=..." lines for the given keys from src -> dst.
strip_active_keys() {
   local src="$1" dst="$2" keys="" k
   shift 2
   for k in "$@"; do
      keys+="${keys:+|}${k}"
   done
   sed -E "/^[[:space:]]*(${keys})[[:space:]]*=/d" "$src" > "$dst"
}

# Copy src -> dst, dropping active managed keys that affect mainnet:
# keys in the global section and in [main], including main.<key> prefixes.
# Keys inside [test], [testnet4], [signet], or [regtest] are preserved.
filter_mainnet_keys() {
   local src="$1" dst="$2" keys="" k
   shift 2
   for k in "$@"; do
      keys+="${keys:+|}${k}"
   done
   awk -v keys="$keys" '
      BEGIN {
         n = split(keys, a, "|")
         for (i = 1; i <= n; i++) {
            wanted[a[i]] = 1
         }
         section = ""
      }
      {
         line = $0
         t = line
         sub(/#.*/, "", t)
         gsub(/^[[:space:]]+|[[:space:]]+$/, "", t)

         if (t == "") {
            print line
            next
         }
         if (t ~ /^\[[^]]+\]$/) {
            section = substr(t, 2, length(t) - 2)
            print line
            next
         }
         eq = index(t, "=")
         if (eq == 0) {
            print line
            next
         }
         key = substr(t, 1, eq - 1)
         gsub(/^[[:space:]]+|[[:space:]]+$/, "", key)

         if (section == "" || section == "main") {
            check = key
            if (check ~ /^main\./) {
               check = substr(check, 6)
            }
            if (check in wanted) {
               next
            }
         }
         print line
      }
   ' "$src" > "$dst"
}

# Print the options that apply to mainnet: global keys, [main] keys, and
# main.<key> prefixed keys. Comments are stripped from the printed view.
print_mainnet_config() {
   local file="$1"
   awk '
      BEGIN { section = "" }
      {
         line = $0
         sub(/#.*/, "", line)
         gsub(/^[[:space:]]+|[[:space:]]+$/, "", line)
         if (line == "") {
            next
         }
         if (line ~ /^\[[^]]+\]$/) {
            section = substr(line, 2, length(line) - 2)
            next
         }
         eq = index(line, "=")
         if (eq == 0) {
            next
         }
         key = substr(line, 1, eq - 1)
         gsub(/^[[:space:]]+|[[:space:]]+$/, "", key)

         if (section == "" || section == "main") {
            if (section == "" && key ~ /^main\./) {
               key = substr(key, 6)
            }
            print key "=" substr(line, eq + 1)
         }
      }
   ' "$file"
}

# Overwrite dst in place so its owner and permissions are preserved.
replace_preserving() {
   local src="$1" dst="$2"
   cat -- "$src" > "$dst"
}

validate_torrc() {
   local file="$1" out
   command -v tor >/dev/null 2>&1 || die "tor is not installed."
   if ! out="$(tor --verify-config -f "$file" 2>&1)"; then
      printf '%s\n' "$out" >&2
      return 1
   fi
   return 0
}

enable_tor() {
   systemctl enable tor >/dev/null 2>&1 ||
      systemctl enable tor@default >/dev/null 2>&1 ||
      true
}

restart_tor() {
   if systemctl restart tor >/dev/null 2>&1; then
      return 0
   fi
   if systemctl restart tor@default >/dev/null 2>&1; then
      return 0
   fi
   return 1
}

tor_active() {
   systemctl is-active --quiet tor 2>/dev/null ||
      systemctl is-active --quiet tor@default 2>/dev/null
}

wait_for_loopback_port() {
   local port="$1" tries="${2:-20}" i
   for ((i = 0; i < tries; i++)); do
      if command -v ss >/dev/null 2>&1; then
         if ss -ltn 2>/dev/null | grep -Eq "127\\.0\\.0\\.1:${port}([[:space:]]|$)"; then
            return 0
         fi
      else
         if (exec 3<>"/dev/tcp/127.0.0.1/${port}") 2>/dev/null; then
            exec 3>&-
            return 0
         fi
      fi
      sleep 1
   done
   return 1
}

valid_ipv4() {
   local ip="$1" o
   [[ "$ip" =~ ^([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})$ ]] || return 1
   for o in "${BASH_REMATCH[@]:1}"; do
      ((10#$o <= 255)) || return 1
   done
   return 0
}

valid_cidr() {
   local cidr="$1" ip prefix
   [[ "$cidr" == */* ]] || return 1
   ip="${cidr%/*}"
   prefix="${cidr#*/}"
   valid_ipv4 "$ip" || return 1
   [[ "$prefix" =~ ^[0-9]+$ ]] || return 1
   ((10#$prefix >= 0 && 10#$prefix <= 32))
}

# Add an rpcauth entry if rpc_user is not already present.
# Prints the generated password once when a new entry is created.
ensure_rpcauth() {
   local conf="$1" rpc_user="$2" pass salt hash
   [[ "$rpc_user" =~ ^[A-Za-z0-9._-]+$ ]] ||
      die "Invalid RPC username '$rpc_user' (use letters, digits, '.', '_', '-')."

   if print_mainnet_config "$conf" | awk -v u="$rpc_user" '
      /^rpcauth=/ {
         line = $0
         sub(/^rpcauth=/, "", line)
         split(line, a, ":")
         if (a[1] == u) found = 1
      }
      END { exit(found ? 0 : 1) }
   '; then
      info "rpcauth entry for '$rpc_user' already exists; keeping existing credentials."
      return 0
   fi

   command -v openssl >/dev/null 2>&1 || die "openssl is required to generate rpcauth."
   pass="$(openssl rand -hex 32)"
   salt="$(openssl rand -hex 16)"
   hash="$(printf '%s' "$pass" | openssl dgst -sha256 -hmac "$salt" | awk '{print $NF}')"
   [[ -n "$hash" ]] || die "Failed to generate rpcauth hash."

   # The leading newline avoids joining this line to a file without a final
   # newline. Give the entry its own [main] section so it stays mainnet-only
   # even if the file ends in another network section.
   printf '\n[main]\n# rpcauth added by tor-bitcoin scripts for %s\n' "$rpc_user" >> "$conf"
   printf 'rpcauth=%s:%s$%s\n' "$rpc_user" "$salt" "$hash" >> "$conf"
   printf '\nRPC username: %s\nRPC password: %s\n' "$rpc_user" "$pass"
   info "Save this password now; it is not stored in bitcoin.conf."
}
