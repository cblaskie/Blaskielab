#!/usr/bin/env bash
# Run on Vault BEFORE switching from the restricted, signup-enabled stack.
set -euo pipefail
count_users() {
  docker exec sparkyfitness-db psql -XAtq -v ON_ERROR_STOP=1 -U sparky -d sparkyfitness_db \
    -c 'SELECT count(*) FROM public."user"'
}
[[ $(count_users) == 0 ]] || { echo "Stop. Check existing accounts before linking Pocket ID."; exit 1; }
read -rp "Exact Pocket ID email: " email
[[ $email == ?*@?*.?* ]] || { echo "Invalid email"; exit 1; }
read -rp "Create the first admin for $email? Type YES to continue: " answer
[[ $answer == YES ]] || exit 1
docker exec -i sparkyfitness-server node - "$email" <<'JS'
const {randomBytes} = require("node:crypto");
async function main() {
  const env = process.env;
  if (env.SPARKY_FITNESS_DISABLE_SIGNUP !== "false" || env.SPARKY_FITNESS_EMAIL_HOST)
    throw Error("Requires private first-run mode with signup enabled and SMTP off");
  const email = process.argv[2];
  const result = await fetch("http://127.0.0.1:3010/api/auth/sign-up/email", {
    method: "POST", redirect: "error",
    headers: { "Content-Type": "application/json", Origin: env.SPARKY_FITNESS_FRONTEND_URL },
    body: JSON.stringify({name: email.split("@")[0], email, password: randomBytes(32).toString("hex") + "Aa1!"})
  });
  if (!result.ok) throw Error("Signup returned HTTP " + result.status);
  const data = await result.json();
  if (data.user?.email?.toLowerCase() !== email.toLowerCase()) throw Error("Check account before continuing");
}
main().catch(err => { console.error(err.message); process.exitCode = 1; });
JS
[[ $(count_users) == 1 ]] || { echo "Unexpected account count. Stop and investigate."; exit 1; }
echo "Account created. Set this same admin email in Komodo and deploy the Pocket ID stack."
