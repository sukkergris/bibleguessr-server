# Let the nginx routing test create its own certificates

**As** the developer of bibleguessr,
**I want** `task docker:nginx:test` to create the certificates it needs,
**so that** it runs on any machine without preparing files first.

To be done locally, not on the production server.

## Background

The test copies `development/letsencrypt/` into a throwaway nginx container.
That folder is ignored by git, so a fresh clone has no certificates. The test
then stops at `nginx -t` with `cannot load certificate` before it has checked
anything. The certificates must also match `DOMAIN_BG` and `DOMAIN_VW` in
`env/nginx.env`, which differ between machines.

The test uses `curl -k`, so self-signed certificates are enough.

## Step by step

All code changes are in `scripts/test/nginx-routing.sh`.

1. Get the latest version:

   ```bash
   git pull
   ```

2. Add a variable below `CLI=bg-routing-cli`:

   ```bash
   CERT_DIR=""
   ```

3. Replace `cleanup` so it also removes the temporary certificates:

   ```bash
   cleanup() {
       docker rm -f "$SUT" "$API" "$CLI" >/dev/null 2>&1
       docker network rm "$NET" >/dev/null 2>&1
       [[ -n "$CERT_DIR" ]] && rm -rf "$CERT_DIR"
       CERT_DIR=""
   }
   ```

4. Add this function below `cleanup`:

   ```bash
   # Self-signed certificates that only live as long as the test.
   create_certs() {
       local domain dir
       CERT_DIR="$(mktemp -d)"
       for domain in "$DOMAIN" "$VAULT_DOMAIN"; do
           dir="${CERT_DIR}/live/${domain}"
           mkdir -p "$dir"
           if ! openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 \
               -nodes -days 2 -subj "/CN=${domain}" \
               -keyout "${dir}/privkey.pem" -out "${dir}/fullchain.pem" 2>/dev/null; then
               log::error "Could not create a certificate for ${domain}"
               exit 1
           fi
       done
   }
   ```

5. In `start_containers`, replace the line that copies
   `development/letsencrypt/` with:

   ```bash
   docker cp "${CERT_DIR}/." "$SUT:/etc/letsencrypt/"
   ```

6. In `main`, call the function just before `start_containers`, after the
   `trap` line:

   ```bash
   create_certs
   start_containers
   ```

7. Check the syntax and run the test:

   ```bash
   bash -n scripts/test/nginx-routing.sh
   task docker:nginx:test
   ```

   Expect `39/39 checks passed`.

8. Check that nothing is left behind. Both commands should print nothing new:

   ```bash
   docker ps -a --filter name=bg-routing
   git status --short
   ```

9. Move this file to `docs/SCRUM/DONE/`, then commit and push.

## Acceptance criteria

- [ ] The test passes in a fresh clone with only `env/*.env` in place.
- [ ] It does not read or change `development/letsencrypt/`.
- [ ] The temporary certificates are removed, also when the test fails.

## Good to know

- `openssl` must be installed where the test runs.
- The development certificates are still needed to run the site locally. Only
  the test stops using them.
