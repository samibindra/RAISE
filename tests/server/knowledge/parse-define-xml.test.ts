import { describe, expect, it } from "vitest"

import { parseDefineXml } from "@/lib/server/knowledge/parse-define-xml"

/** Minimal ODM fragment so tests do not depend on `docs/examples/define.xml`. */
const MINIMAL_DEFINE = `<?xml version="1.0" encoding="UTF-8"?>
<ODM>
  <Study OID="S">
    <MetaDataVersion OID="MDV">
      <ItemGroupDef OID="IG.ADSL" Name="ADSL" Purpose="Analysis">
        <Description><TranslatedText>Subject-Level Analysis Dataset</TranslatedText></Description>
        <Structure>One record per subject</Structure>
        <Class>SUBJECT</Class>
        <ItemRef ItemOID="ID.USUBJID"/>
        <leaf href="adsl.xpt"/>
      </ItemGroupDef>
      <ItemDef OID="ID.USUBJID" Name="USUBJID">
        <Description><TranslatedText>Subject Identifier</TranslatedText></Description>
      </ItemDef>
    </MetaDataVersion>
  </Study>
</ODM>`

describe("parseDefineXml", () => {
  it("extracts ADaM analysis datasets from Define-XML markup", () => {
    const datasets = parseDefineXml(MINIMAL_DEFINE)
    const datasetNames = datasets.map((d) => d.name)
    expect(datasetNames).toContain("ADSL")
  })

  it("captures dataset descriptions, leaf references, and variables", () => {
    const datasets = parseDefineXml(MINIMAL_DEFINE)
    const adsl = datasets.find((d) => d.name === "ADSL")
    expect(adsl).toMatchObject({
      name: "ADSL",
      label: "Subject-Level Analysis Dataset",
      structure: "One record per subject",
      leaf: "adsl.xpt",
    })
    expect(adsl?.variables.map((v) => v.name)).toContain("USUBJID")
  })
})
