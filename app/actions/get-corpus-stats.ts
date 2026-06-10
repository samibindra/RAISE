"use server"

import { existsSync, statSync } from "node:fs"
import { basename, relative } from "node:path"

import {
  getKnowledgeBase,
  networkEvidenceCorpusJsonPath,
  repositoryEvidenceCorpusJsonPath,
} from "@/lib/server/copilot/knowledge-base"
import type { EvidencePool } from "@/lib/server/copilot/schemas"

const MAX_DOCUMENT_ROWS = 8_000
const MAX_ANALYSIS_ROWS = 8_000
const MAX_SAS_ROWS = 8_000

export type CorpusDocumentRow = {
  id: string
  path: string
  title: string
  sourceType: string
}

export type CorpusAnalysisDataSetRow = {
  path: string
  datasetName: string
}

export type CorpusSasProgramRow = {
  path: string
  fileName: string
}

export type CorpusStats = {
  evidencePool: EvidencePool
  /** Rows in the retrieval index (one per evidence document; large PDFs become many chunks). */
  totalDocuments: number
  /** Distinct `path` values on evidence documents (closer to “source files”). */
  distinctSourcePaths: number
  generatedAt: string
  embeddingModel: string
  datasetsCount: number
  programsCount: number
  /** Repo: `data/copilot/evidence-corpus.json`; network: `evidence-corpus.network.json` (relative when under cwd). */
  corpusJsonRelativePath: string
  /** Filesystem mtime of the corpus JSON when readable (ISO), else null. */
  corpusFileModifiedAt: string | null
  documentsByType: Record<string, number>
  uniqueDatasetNames: string[]
  documentsWithEmbeddings: number
  /** All indexed documents (for Knowledge base “Total documents” list). */
  documentRows: CorpusDocumentRow[]
  /** Transport / define datasets with dataset name + path. */
  analysisDataSetRows: CorpusAnalysisDataSetRow[]
  /** SAS programs: file name + full path (deduped by path). */
  sasProgramRows: CorpusSasProgramRow[]
}

/**
 * Repository corpora used to label bundled PDFs as `network-file` (same as Samba). Remap for stats/UI
 * when the path is clearly under `docs/examples/` so the Knowledge base matches the selected pool.
 */
function statsSourceTypeForRow(evidencePool: EvidencePool, doc: { sourceType: string; path: string }): string {
  const p = doc.path.replace(/\\/g, "/")
  if (
    evidencePool === "repository" &&
    doc.sourceType === "network-file" &&
    (p.includes("docs/examples/") || p.startsWith("docs/examples/"))
  ) {
    return "repository-doc"
  }
  return doc.sourceType
}

function corpusJsonDisplayMeta(evidencePool: EvidencePool): {
  corpusJsonRelativePath: string
  corpusFileModifiedAt: string | null
} {
  const abs = evidencePool === "repository" ? repositoryEvidenceCorpusJsonPath() : networkEvidenceCorpusJsonPath()
  const cwd = process.cwd()
  let corpusJsonRelativePath = abs
  try {
    corpusJsonRelativePath = relative(cwd, abs).replace(/\\/g, "/") || abs.replace(/\\/g, "/")
  } catch {
    corpusJsonRelativePath = abs.replace(/\\/g, "/")
  }
  if (!existsSync(abs)) {
    return { corpusJsonRelativePath, corpusFileModifiedAt: null }
  }
  return {
    corpusJsonRelativePath,
    corpusFileModifiedAt: new Date(statSync(abs).mtimeMs).toISOString(),
  }
}

export async function getCorpusStats(evidencePool: EvidencePool = "repository"): Promise<CorpusStats> {
  const { corpus } = getKnowledgeBase(evidencePool)
  const { corpusJsonRelativePath, corpusFileModifiedAt } = corpusJsonDisplayMeta(evidencePool)

  const documentsByType: Record<string, number> = {}
  const datasetNames = new Set<string>()
  let documentsWithEmbeddings = 0
  const pathSet = new Set<string>()

  for (const doc of corpus.documents) {
    const st = statsSourceTypeForRow(evidencePool, doc)
    documentsByType[st] = (documentsByType[st] || 0) + 1
    if (doc.embedding && doc.embedding.length > 0) documentsWithEmbeddings++
    for (const name of doc.datasetNames) datasetNames.add(name)
    pathSet.add(doc.path.replace(/\\/g, "/"))
  }

  const documentRows: CorpusDocumentRow[] = corpus.documents
    .map((doc) => ({
      id: doc.id,
      path: doc.path.replace(/\\/g, "/"),
      title: doc.title,
      sourceType: statsSourceTypeForRow(evidencePool, doc),
    }))
    .sort((a, b) => a.path.localeCompare(b.path))
    .slice(0, MAX_DOCUMENT_ROWS)

  const analysisDataSetRows: CorpusAnalysisDataSetRow[] = []
  const sasProgramRows: CorpusSasProgramRow[] = []
  const sasPathsSeen = new Set<string>()

  if (evidencePool === "repository") {
    for (const d of corpus.datasets) {
      const pathLabel = d.leaf
        ? `repository · ${d.leaf.replace(/\\/g, "/")}`
        : d.structure?.replace(/\\/g, "/") || "repository dataset metadata"
      analysisDataSetRows.push({
        path: pathLabel,
        datasetName: d.name,
      })
    }
    analysisDataSetRows.sort((a, b) => a.datasetName.localeCompare(b.datasetName))

    for (const p of corpus.programs) {
      const pathNorm = p.path.replace(/\\/g, "/")
      if (sasPathsSeen.has(pathNorm)) continue
      sasPathsSeen.add(pathNorm)
      sasProgramRows.push({
        path: pathNorm,
        fileName: basename(p.path),
      })
    }
    sasProgramRows.sort((a, b) => a.path.localeCompare(b.path))
  } else {
    for (const doc of corpus.documents) {
      const p = doc.path.replace(/\\/g, "/")
      if (/\.(sas7bdat|xpt)$/i.test(p)) {
        const base = basename(doc.path)
        const datasetName =
          doc.datasetNames[0] ?? base.replace(/\.[^.]+$/i, "").toUpperCase()
        analysisDataSetRows.push({ path: p, datasetName })
      }
      if (
        doc.sourceType === "program" ||
        ((doc.sourceType === "network-file" || doc.sourceType === "repository-doc") && /\.sas$/i.test(p))
      ) {
        if (sasPathsSeen.has(p)) continue
        sasPathsSeen.add(p)
        sasProgramRows.push({
          path: p,
          fileName: basename(doc.path),
        })
      }
    }
    analysisDataSetRows.sort((a, b) => a.path.localeCompare(b.path))
    sasProgramRows.sort((a, b) => a.path.localeCompare(b.path))
  }

  const datasetsCount =
    evidencePool === "repository" ? corpus.datasets.length : analysisDataSetRows.length
  const programsCount = evidencePool === "repository" ? corpus.programs.length : sasProgramRows.length

  return {
    evidencePool,
    totalDocuments: corpus.documents.length,
    distinctSourcePaths: pathSet.size,
    generatedAt: corpus.generatedAt,
    embeddingModel: corpus.embeddingModel ?? "unknown",
    corpusJsonRelativePath,
    corpusFileModifiedAt,
    datasetsCount,
    programsCount,
    documentsByType,
    uniqueDatasetNames: Array.from(datasetNames).sort(),
    documentsWithEmbeddings,
    documentRows,
    analysisDataSetRows: analysisDataSetRows.slice(0, MAX_ANALYSIS_ROWS),
    sasProgramRows: sasProgramRows.slice(0, MAX_SAS_ROWS),
  }
}
