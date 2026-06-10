/** Fired on `window` after a successful network corpus rebuild so UI (e.g. Knowledge base stats) can refetch. */
export const NETWORK_CORPUS_REBUILT_EVENT = "regulatory-response:network-corpus-rebuilt"

/** Fired after a successful repository corpus rebuild (`evidence-corpus.json`). */
export const REPOSITORY_CORPUS_REBUILT_EVENT = "regulatory-response:repository-corpus-rebuilt"

export function dispatchNetworkCorpusRebuilt(): void {
  if (typeof window === "undefined") return
  window.dispatchEvent(new Event(NETWORK_CORPUS_REBUILT_EVENT))
}

export function dispatchRepositoryCorpusRebuilt(): void {
  if (typeof window === "undefined") return
  window.dispatchEvent(new Event(REPOSITORY_CORPUS_REBUILT_EVENT))
}
