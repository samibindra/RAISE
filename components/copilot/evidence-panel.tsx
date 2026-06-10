"use client"

import { useState } from "react"

import { fileNameFromPath } from "@/lib/copilot/path-display"
import type { EvidenceHit, RetrievalMetadata } from "@/lib/server/copilot/schemas"
import { Badge } from "@/components/ui/badge"
import { FormattedText } from "@/components/copilot/formatted-text"
import { Separator } from "@/components/ui/separator"
import { HelpIcon } from "@/components/copilot/verbose-context"

type EvidencePanelProps = {
  evidence: EvidenceHit[]
  pending: boolean
  retrievalMetadata?: RetrievalMetadata | null
}

const REPO_EVIDENCE_DISPLAY_LIMIT = 8
const NETWORK_EVIDENCE_DISPLAY_LIMIT = 36

function semanticSimilarityDisplayPercent(similarity: number): number {
  const clamped = Math.max(0, Math.min(1, similarity))
  return Math.round(clamped * 100)
}

function EvidenceRow({
  hit,
  index,
  semanticEnabled,
  topSimilarity,
}: {
  hit: EvidenceHit
  index: number
  semanticEnabled: boolean
  topSimilarity: number | null
}) {
  const sim = hit.vectorSimilarity
  const showSemantic = semanticEnabled && sim !== null && sim > 0
  const cosinePct = showSemantic ? semanticSimilarityDisplayPercent(sim) : null
  const top = topSimilarity && topSimilarity > 0 ? topSimilarity : null
  const ofBestPct =
    showSemantic && top !== null && sim !== null ? Math.round((sim / top) * 100) : null

  return (
    <div className="evidence-row group">
      {/* Left: rank indicator */}
      <div className="evidence-rank">
        <span className="text-[0.6875rem] font-semibold tabular-nums text-muted-foreground">
          {String(index + 1).padStart(2, "0")}
        </span>
      </div>

      {/* Main content */}
      <div className="min-w-0 flex-1">
        <div className="flex items-start justify-between gap-4">
          <div className="min-w-0 flex-1">
            <h3 className="text-[0.9375rem] font-semibold leading-snug text-foreground">
              {hit.document.title}
              <HelpIcon tooltip="The evidence title identifies the matched repo asset - a SAS program, dataset definition, or README section. Click to understand what this asset contains." />
            </h3>
            <p className="mt-1 font-mono text-[0.75rem] leading-snug">
              <span className="font-semibold text-muted-foreground">File: </span>
              <span className="font-medium text-foreground/90">{fileNameFromPath(hit.document.path)}</span>
            </p>
            {hit.document.relativePath ? (
              <p className="mt-1 text-[0.6875rem] leading-relaxed">
                <span className="font-semibold text-muted-foreground">Path under share root: </span>
                <span className="font-mono text-muted-foreground">{hit.document.relativePath}</span>
              </p>
            ) : null}
            <p className="mt-1.5 text-[0.6875rem] leading-relaxed">
              <span className="font-semibold text-muted-foreground">Full path (UNC / absolute): </span>
              <span className="font-mono break-all text-muted-foreground">{hit.document.path}</span>
            </p>
          </div>
          <Badge
            variant="outline"
            className="shrink-0 rounded-md font-heading text-[0.625rem] uppercase tracking-wider"
          >
            {hit.document.sourceType}
          </Badge>
        </div>

        <div className="mt-1.5 flex items-start gap-2">
          <div className="text-sm leading-relaxed text-foreground/80">
            <FormattedText text={hit.retrievalReason} />
            <HelpIcon tooltip="The retrieval reason explains why this particular evidence item was ranked here - e.g. keyword overlap with your question, matching dataset names, or output family alignment." />
          </div>
        </div>

        {/* Tags row */}
        {(hit.document.datasetNames.length > 0 || hit.document.outputFamilies.length > 0) && (
          <div className="mt-2.5 flex flex-wrap items-center gap-1.5">
            {hit.document.datasetNames.map((name) => (
              <Badge
                key={`ds-${name}`}
                variant="secondary"
                className="rounded-md text-[0.6875rem]"
              >
                {name}
              </Badge>
            ))}
            {hit.document.outputFamilies.map((family) => (
              <Badge
                key={`of-${family}`}
                variant="outline"
                className="rounded-md text-[0.6875rem]"
              >
                {family}
              </Badge>
            ))}
            <HelpIcon tooltip="Tags show which ADaM datasets this evidence uses and which output family it belongs to (e.g. ae-overall, soc-pt, eair). These help you understand the evidence's scope." />
          </div>
        )}
      </div>

      {/* Semantic match (cosine similarity, 0–100%) */}
      <div className="evidence-semantic w-[5.5rem] shrink-0 text-right">
        {showSemantic && cosinePct !== null ? (
          <div className="flex flex-col items-end gap-0.5">
            <span className="text-[0.8125rem] font-semibold tabular-nums text-foreground">{cosinePct}%</span>
            {ofBestPct !== null && ofBestPct < 100 ? (
              <span className="text-[0.625rem] tabular-nums text-muted-foreground">{ofBestPct}% of best</span>
            ) : null}
          </div>
        ) : (
          <span
            className="text-[0.8125rem] tabular-nums text-muted-foreground"
            title={
              semanticEnabled
                ? "No embedding for this chunk — semantic score unavailable."
                : "Semantic scores need corpus embeddings (set MGA_TOKEN and run npm run ingest)."
            }
          >
            —
          </span>
        )}
      </div>
    </div>
  )
}

function retrievalSummary(meta: RetrievalMetadata): string {
  const pool = meta.evidencePool === "network" ? "Network share" : "Repository"
  const mode =
    meta.method === "vector-primary"
      ? "vector-first"
      : meta.method === "hybrid"
        ? "hybrid"
        : "keyword-only"
  return `${pool} · ${mode}`
}

export function EvidencePanel({ evidence, pending, retrievalMetadata }: EvidencePanelProps) {
  const [expanded, setExpanded] = useState(false)
  const displayLimit =
    retrievalMetadata?.evidencePool === "network"
      ? NETWORK_EVIDENCE_DISPLAY_LIMIT
      : REPO_EVIDENCE_DISPLAY_LIMIT

  const visibleEvidence =
    !expanded && evidence.length > displayLimit ? evidence.slice(0, displayLimit) : evidence

  if (pending) {
    return (
      <div className="space-y-4 animate-in">
        <div className="pipeline-progress" />
        <div className="skeleton-stagger space-y-3">
          {Array.from({ length: 4 }).map((_, i) => (
            <div key={i} className="skeleton-block flex gap-4 p-4">
              <div className="h-5 w-8 shrink-0 rounded bg-border/50" />
              <div className="flex-1 space-y-2">
                <div className="h-4 w-3/5 rounded bg-border/60" />
                <div className="h-3 w-full rounded bg-border/40" />
                <div className="flex gap-2">
                  <div className="h-5 w-14 rounded-full bg-border/50" />
                  <div className="h-5 w-16 rounded-full bg-border/50" />
                </div>
              </div>
            </div>
          ))}
        </div>
      </div>
    )
  }

  if (evidence.length === 0) {
    return (
      <div className="py-12 text-center">
        <p className="text-sm text-muted-foreground">
          No evidence ranked yet. Results appear here after the copilot retrieves matching assets.
        </p>
      </div>
    )
  }

  const semanticEnabled =
    !!retrievalMetadata && retrievalMetadata.method !== "keyword-only"

  return (
    <div className="stagger-children space-y-0">
      {retrievalMetadata ? (
        <div className="mb-4 rounded-lg border border-[#00BCFF]/20 bg-[#00BCFF]/[0.06] px-4 py-3 text-[0.8125rem] text-[#10384F]">
          <span className="font-semibold">Active index:</span>{" "}
          <span className="tabular-nums">{retrievalSummary(retrievalMetadata)}</span>
          {retrievalMetadata.topSimilarity !== null && retrievalMetadata.topSimilarity > 0 && (
            <span className="ml-2 text-muted-foreground">
              · top semantic match {semanticSimilarityDisplayPercent(retrievalMetadata.topSimilarity)}%
            </span>
          )}
        </div>
      ) : null}
      {/* Column headers */}
      <div className="flex items-center gap-4 px-4 pb-3">
        <span className="w-8 text-[0.625rem] font-semibold uppercase tracking-wider text-muted-foreground">
          #
        </span>
        <span className="min-w-0 flex-1 text-[0.625rem] font-semibold uppercase tracking-wider text-muted-foreground">
          Source &middot; Relevance &middot; Tags
          <HelpIcon tooltip="Evidence items are ranked by relevance score. Each row shows a matched repo asset (SAS program, dataset, or brief), why it was retrieved, and its associated datasets and output families." />
        </span>
        <span className="w-[5.5rem] shrink-0 text-right text-[0.625rem] font-semibold uppercase tracking-wider text-muted-foreground">
          Semantic
          <HelpIcon tooltip="Cosine similarity between your question and this evidence (0–100%), when the corpus has embeddings. Lower rows may show '% of best' versus the strongest semantic match in this result set." />
        </span>
      </div>
      <Separator />

      {visibleEvidence.map((hit, index) => (
        <EvidenceRow
          key={hit.document.id}
          hit={hit}
          index={index}
          semanticEnabled={semanticEnabled}
          topSimilarity={retrievalMetadata?.topSimilarity ?? null}
        />
      ))}

      {evidence.length > displayLimit && (
        <div className="pt-4 text-center">
          <button
            type="button"
            onClick={() => setExpanded((prev) => !prev)}
            className="focus-ring rounded-md px-4 py-2 text-sm font-semibold text-primary transition-colors hover:bg-secondary"
          >
            {expanded
              ? "Show fewer"
              : `Show all ${evidence.length} evidence items`}
          </button>
        </div>
      )}
    </div>
  )
}
