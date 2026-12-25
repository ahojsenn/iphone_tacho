// Setzt den Status einer Karte auf dem GitHub-Projekt „Tacho“ anhand eines Labels „status:…“.
// Aufruf durch .github/workflows/board-status.yml; der Token kommt aus dem Secret PROJECT_TOKEN.
import { pathToFileURL } from "node:url";

/** Label → Spalte auf dem Board. „Fertig“ fehlt absichtlich: Das setzt GitHub beim Schließen. */
export const STATUS = {
  "status:backlog": "Backlog",
  "status:refinement": "Refinement",
  "status:ready": "Ready for Development",
  "status:entwicklung": "In Entwicklung",
};

/** GraphQL-Anfrage an GitHub; wirft bei HTTP- und GraphQL-Fehlern. */
export function github(token, fetchFn = fetch) {
  return async (query, variables) => {
    const res = await fetchFn("https://api.github.com/graphql", {
      method: "POST",
      headers: { authorization: `Bearer ${token}`, "content-type": "application/json", "user-agent": "tacho-board-status" },
      body: JSON.stringify({ query, variables }),
    });
    const json = await res.json().catch(() => ({}));
    if (!res.ok || json.errors) {
      throw new Error(`GitHub (${res.status}): ${json.errors?.map((e) => e.message).join("; ") ?? json.message ?? "unbekannter Fehler"}`);
    }
    return json.data;
  };
}

/** Karte anlegen (falls sie fehlt) und in die Spalte zum Label verschieben. Gibt den Spaltennamen zurück. */
export async function moveCard({ owner, number, issueId, label }, query) {
  const status = STATUS[label];
  if (!status) throw new Error(`Unbekanntes Label „${label}“. Erlaubt: ${Object.keys(STATUS).join(", ")}`);

  const { user } = await query(
    `query($owner: String!, $number: Int!) {
      user(login: $owner) { projectV2(number: $number) {
        id
        field(name: "Status") { ... on ProjectV2SingleSelectField { id options { id name } } }
      } }
    }`, { owner, number });
  const project = user?.projectV2;
  if (!project) throw new Error(`Projekt ${number} von ${owner} nicht gefunden. Hat der Token das Recht „project“?`);
  const option = project.field?.options?.find((o) => o.name === status);
  if (!option) throw new Error(`Das Board hat keine Spalte „${status}“.`);

  // Liegt die Karte schon auf dem Board, liefert GitHub die vorhandene zurück.
  const { addProjectV2ItemById } = await query(
    `mutation($project: ID!, $issue: ID!) {
      addProjectV2ItemById(input: { projectId: $project, contentId: $issue }) { item { id } }
    }`, { project: project.id, issue: issueId });

  await query(
    `mutation($project: ID!, $item: ID!, $field: ID!, $option: String!) {
      updateProjectV2ItemFieldValue(input: { projectId: $project, itemId: $item, fieldId: $field,
        value: { singleSelectOptionId: $option } }) { projectV2Item { id } }
    }`, { project: project.id, item: addProjectV2ItemById.item.id, field: project.field.id, option: option.id });
  return status;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const { PROJECT_TOKEN, PROJECT_OWNER, PROJECT_NUMBER, ISSUE_ID, LABEL } = process.env;
  try {
    if (!PROJECT_TOKEN) throw new Error("Das Secret PROJECT_TOKEN fehlt (siehe doku/arbeitsweise.md).");
    const status = await moveCard(
      { owner: PROJECT_OWNER, number: Number(PROJECT_NUMBER), issueId: ISSUE_ID, label: LABEL }, github(PROJECT_TOKEN));
    console.log(`Karte liegt jetzt in „${status}“.`);
  } catch (e) {
    console.error(`::error::${e.message}`);
    process.exitCode = 1;
  }
}
