#!/usr/bin/env bash
# On Vault, provision the first account after the Pocket ID stack is deployed.
set -euo pipefail
server=sparkyfitness-server
db=sparkyfitness-db
network=sparkyfitness_database
query() {
  docker exec "$db" psql -XAtq -v ON_ERROR_STOP=1 -U sparky -d sparkyfitness_db -c "$1"
}
empty_db() {
  [[ $(query 'SELECT count(*) FROM public."user"') == 0 ]] ||
    { echo 'Stopped. Check existing accounts before linking Pocket ID.' >&2; exit 1; }
}
empty_db
[[ $(docker inspect -f '{{.State.Running}}' "$server") == true ]]
[[ $(docker network inspect -f '{{.Internal}}' "$network") == true ]]
image=$(docker inspect -f '{{.Image}}' "$server")
email=$(docker exec "$server" printenv SPARKY_FITNESS_ADMIN_EMAIL)
[[ $email == ?*@?*.?* ]] || { echo 'Check admin email in Komodo.'; exit 1; }
echo "Confirm $email is your exact Pocket ID email."
read -rp "Type YES to provision it during a short API outage: " confirm
[[ $confirm == YES ]] || exit 1

# Share only the credentials needed by this same image. No secret files on disk.
settings=$(docker inspect --format '{{range .Config.Env}}{{println .}}{{end}}' "$server" |
  grep -E '^(SPARKY_FITNESS_(DB_(HOST|PORT|NAME|USER|PASSWORD)|APP_DB_(USER|PASSWORD)|API_ENCRYPTION_KEY|FRONTEND_URL|ADMIN_EMAIL)|BETTER_AUTH_SECRET|TZ|NODE_ENV)=')
for key in SPARKY_FITNESS_DB_PASSWORD SPARKY_FITNESS_API_ENCRYPTION_KEY BETTER_AUTH_SECRET; do
  grep -q "^$key=." <<<"$settings" || { echo "Missing $key"; exit 1; }
done
temp=
cleanup() {
  if [[ -n $temp ]]; then docker rm -f "$temp" >/dev/null || echo "Check temporary container $temp" >&2; fi
  docker start "$server" >/dev/null || echo 'Restart sparkyfitness-server in Komodo.' >&2
}
trap cleanup EXIT
trap 'exit 130' INT TERM
docker stop -t 30 "$server" >/dev/null
empty_db
peers=$(docker network inspect -f '{{range .Containers}}{{println .Name}}{{end}}' "$network")
[[ $peers == "$db" ]] || { echo 'Unexpected database network membership. Stopping.'; exit 1; }
temp=$(docker run -d --network "$network" --label traefik.enable=false \
  --env-file <(printf '%s\n' "$settings") \
  -e SPARKY_FITNESS_DISABLE_SIGNUP=false -e SPARKY_FITNESS_DISABLE_EMAIL_LOGIN=false \
  -e SPARKY_FITNESS_FORCE_EMAIL_LOGIN=true -e SPARKY_FITNESS_SERVER_PORT=3010 \
  -e SPARKY_FITNESS_DISABLE_SCHEDULED_JOBS=true "$image")
unset settings
docker exec -i "$temp" node - <<'JS'
const { randomBytes } = require('node:crypto');
async function create() {
  const email = process.env.SPARKY_FITNESS_ADMIN_EMAIL;
  const url = 'http://127.0.0.1:3010/api/auth/';
  for (let i = 0; i < 60; i++) {
    try {
      const res = await fetch(url+'get-session', {signal: AbortSignal.timeout(2000)});
      if (res.ok) break;
    } catch {}
    if (i === 59) throw Error('Temporary server failed readiness check');
    await new Promise(resolve => setTimeout(resolve,1000));
  }
  const r = await fetch(url+'sign-up/email', {
    method:'POST', redirect:'error', signal:AbortSignal.timeout(20000),
    headers:{'Content-Type':'application/json',Origin:process.env.SPARKY_FITNESS_FRONTEND_URL},
    body:JSON.stringify({name:email.split('@')[0], email,password:randomBytes(32).toString('hex')+'Aa1!'})
  });
  if (!r.ok) throw Error('Signup returned HTTP '+r.status);
  if ((await r.json()).user?.email?.toLowerCase() !== email.toLowerCase()) throw Error('Check created account');
}
create().catch(e=>{console.error(e.message);process.exitCode=1});
JS
[[ $(query 'SELECT lower(email) FROM public."user"') == "${email,,}" ]] || { echo 'Check account before continuing.'; exit 1; }
echo 'Account created. Restoring the normal API. Allow a minute before signing in with Pocket ID.'
