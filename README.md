# ncaab-odds-relay

Every 30 minutes (9am to midnight Eastern), a GitHub Actions job pulls college basketball moneylines from
The Odds API and saves each response here, gzipped and named by the UTC minute it was pulled:
`odds/<YYYYMMDD>/<YYYYMMDDTHHMMZ>.json.gz`. A research project picks these files up later.

- It skips the pull when no game starts in the next 16 hours. That check uses a free API call.
- It stops pulling if fewer than 1,500 API credits remain.
- The API key is stored as the repository secret `ODDS_API_KEY`. It is never written to this repo.
- Files older than 45 days are removed.
