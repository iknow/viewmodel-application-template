{ postgresql, opensearch, memcached, redis,
  buildEnv, coreutils, jq, gnused, writeShellScriptBin, writeText, writeTextFile, runtimeShell, sandbox, lib }:

let
  envOr = var: default:
    let
      value = builtins.getEnv var;
    in if value != "" then value else default;

  esHome = envOr "ES_HOME" "$PWD/tmp/opensearch-${opensearch.version}";
  pgHome = envOr "PG_HOME" "$PWD/tmp/postgresql-${lib.versions.major postgresql.version}";
  redisHome = "$PWD/tmp/redis";

  esJavaSecurityPolicy = writeTextFile {
    name="es-security-policy";
    text=''
      grant {
      permission java.io.FilePermission "${builtins.storeDir}/-", "read";
      };
    '';
  };

  setupConfig = serviceName: bindings:
    let
      envFile = "tmp/${serviceName}-config.json";
      envFileTmp = "${envFile}.tmp";
    in
    ''
      cleanup() {
        rm -f "${envFile}" "${envFileTmp}"
      }
      trap cleanup EXIT

      generateConfig() {
        ${jq}/bin/jq -n '$ARGS.named' \
        ${lib.concatStringsSep " \\\n" (lib.mapAttrsToList (exportName: expr:
          ''--arg '${exportName}' "${expr}"''
        ) bindings)}
      }

      mkdir -p "$(dirname "${envFile}")"
      generateConfig > "${envFileTmp}"
      mv -f "${envFileTmp}" "${envFile}"
    '';

  start-opensearch = writeShellScriptBin "start-opensearch" ''
    set -euo pipefail

    export PATH=${lib.makeBinPath [ coreutils ]}

    STATE_DIR="''${STATE_DIR:-${esHome}}"
    PORT="''${PORT:-9200}"

    network_host=''${OPENSEARCH_NETWORK_HOST:-_local_}
    export OPENSEARCH_HOME="''${STATE_DIR}"
    export OPENSEARCH_JAVA_OPTS="-Xms1024m -Xmx1024m -Djava.security.policy=${esJavaSecurityPolicy}"

    mkdir -p "$OPENSEARCH_HOME"

    ln -sfT ${opensearch}/lib     "$OPENSEARCH_HOME/lib"
    ln -sfT ${opensearch}/modules "$OPENSEARCH_HOME/modules"
    ln -sfT ${opensearch}/agent   "$OPENSEARCH_HOME/agent"

    mkdir -p "$OPENSEARCH_HOME/logs"

    mkdir -p "$OPENSEARCH_HOME/config"
    mkdir -p "$OPENSEARCH_HOME/config/scripts"

    ln -sfT ${opensearch}/config/jvm.options "$OPENSEARCH_HOME/config/jvm.options"

    cat <<OPENSEARCH_CONFIG > "$OPENSEARCH_HOME/config/opensearch.yml"
    network.host: $network_host
    discovery.type: single-node
    http.port: $PORT
    transport.tcp.port: $((PORT + 1))
    cluster.name: demoapp-nix
    cluster.routing.allocation.disk.threshold_enabled: false
    OPENSEARCH_CONFIG

    install -m 0644 \
      ${opensearch}/config/log4j2.properties "$OPENSEARCH_HOME/config"

    # Configure Rails
    ${setupConfig "opensearch" {
      OPENSEARCH_HOST = "localhost:$PORT";
    }}

    cd "$OPENSEARCH_HOME"

    # Start opensearch
    exec "${sandbox opensearch {
      profile = ./sandbox-profiles/opensearch.sb;
      stateDir = "$PWD";
    }}/bin/opensearch"
  '';

  postgresqlConfig = writeTextFile {
    name = "postgresql.conf";
    text = ''
      log_destination = 'stderr'
      autovacuum = off

      # Restore the default configuration for psql on nixpkgs on linux. Nixpkgs
      # defaults to /run/postgresql on linux, which is not writable by the
      # default user. In our use case, it makes more sense to use /tmp. Linux
      # users will have to configure psql to find this directory, but it's
      # better than not binding at all.
      unix_socket_directories = '/tmp'
      fsync = off
      synchronous_commit = off
      full_page_writes = off
    '';
  };

  postgresqlHbaConfig = writeTextFile {
    name = "pg_hba.conf";
    text = ''
      # TYPE  DATABASE        USER            ADDRESS                 METHOD
      # "local" is for Unix domain socket connections only
      local   all             all                                     trust
      # IPv4 local connections:
      host    all             all             127.0.0.1/32            trust
      # IPv6 local connections:
      host    all             all             ::1/128                 trust
      # Allow replication connections from localhost, by a user with the
      # replication privilege.
      local   replication     all                                     trust
      host    replication     all             127.0.0.1/32            trust
      host    replication     all             ::1/128                 trust
    '';
  };

  start-postgresql =
    let
      sandbox' = x: sandbox x {
        profile = ./sandbox-profiles/postgres.sb;
        stateDir = "$STATE_DIR";
      };
    in
  writeShellScriptBin "start-postgresql" ''
    set -euo pipefail

    export PATH=${lib.makeBinPath [ coreutils ]}

    PORT="''${PORT:-5432}"
    export STATE_DIR="''${STATE_DIR:-${pgHome}}"

    mkdir -p "$STATE_DIR"

    # Initialise the database.
    if ! test -e "$STATE_DIR/PG_VERSION"; then
      ${sandbox' postgresql}/bin/initdb -U rails -D "$STATE_DIR" -E utf-8 --no-locale
    fi

    ln -fs ${postgresqlConfig} "$STATE_DIR/postgresql.conf"

    # When running in Docker Compose, allow exposing the database to the backend
    rm -f "$STATE_DIR/pg_hba.conf"
    if test -n "''${TRUST_HOST:-}"; then
      (
        cat ${postgresqlHbaConfig}
        echo "host all all "$TRUST_HOST" trust"
      ) > "$STATE_DIR/pg_hba.conf"
    else
      ln -fs ${postgresqlHbaConfig} "$STATE_DIR/pg_hba.conf"
    fi

    # Configure Rails
    ${setupConfig "database" {
      RAILS_DATABASE_HOST = "127.0.0.1"; # avoid socket
      RAILS_DATABASE_PORT = "$PORT";
    }}

    exec ${sandbox' postgresql}/bin/postgres -D "$STATE_DIR" -i -p $PORT
  '';

  start-memcached = writeShellScriptBin "start-memcached" ''
    set -euo pipefail
    PORT="''${PORT:-11211}"

    # Configure Rails
    ${setupConfig "memcached" {
      MEMCACHED_SERVERS = ''[\"localhost:$PORT\"]'';
    }}

    exec ${sandbox memcached {
      profile = ./sandbox-profiles/memcached.sb;
    }}/bin/memcached -p $PORT
  '';

  start-redis = writeShellScriptBin "start-redis" ''
    set -euo pipefail

    export PATH=${lib.makeBinPath [ coreutils ]}

    PORT="''${PORT:-6379}"
    export STATE_DIR="''${STATE_DIR:-${redisHome}}"

    # Configure iknow
    ${setupConfig "redis" {
      REDIS_URL = "redis://127.0.0.1:$PORT";
    }}

    mkdir -p "$STATE_DIR"
    cd "$STATE_DIR"
    exec ${sandbox redis {
      profile = ./sandbox-profiles/redis.sb;
      stateDir = "$PWD";
    }}/bin/redis-server --port $PORT --protected-mode "''${PROTECTED_MODE:-yes}"
  '';
in

{
  procfile = writeText "services-procfile" ''
    opensearch: ${start-opensearch}/bin/start-opensearch
    postgresql: ${start-postgresql}/bin/start-postgresql
    memcached: ${start-memcached}/bin/start-memcached
    redis: ${start-redis}/bin/start-redis
  '';

  environment = buildEnv {
    name = "demoapp-services";
    paths = [start-postgresql start-opensearch start-memcached start-redis];
  };

  stateDirs = {
    inherit pgHome;
  };

  inherit start-opensearch start-postgresql start-memcached start-redis;
}
