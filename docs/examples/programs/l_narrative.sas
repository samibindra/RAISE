/*******************************************************************************
 * Bayer AG
 * Study            :
 * Proj/Subst/GIAD  : 3427080 / BAY 3427080, ELINZANETANT BAY3427080 NK1-3 RA Vasomotor Symptoms
 *******************************************************************************
 *Name of program**************************************************************/
   %iniprog(name = l_narrative, print2file=N, log2file = Y);
/*
 * Purpose          : Create intermediate datasets for narrative
 * Programming Spec :
 * Validation Level : 1 - Verification by Review
 * SAS Version      : Linux 9.4
 *******************************************************************************
 * Pre-conditions   :
 * Post-conditions  :
 * Comments         :
 *******************************************************************************
 * Author(s)        : gmrpb (Fiona Yan) / date: 21JAN2025
 * Reference prog   : /var/swan/root/bhc/3427080/21810/stat/query01/prod/pgms/l_narrative.sas (ggqct (Jose Diaz) / date: 09APR2024)
 ******************************************************************************/
/* Changed by       : gmrpb (Fiona Yan) / date: 24JAN2025
 * Reason           :update to only generate for the three subjects
 ******************************************************************************/

/*< Narrative outputs per subject */
%LET template_file = &prgdir/ia_main001_q015_narrative_template_.docx;

%LET outprefix = &outdir/ir3_21810_narrative_;

/*< Narrative outputs per criteria */

%LET docfish_template =ia_main001_q015_all_in_one_docfish.docx;
%LET finalOutPrefix = ia_ph_narrative_crit;


********************************************************************************************;
* create single documents;
********************************************************************************************;

%* check the Word template once;
/* remove errors */
/*
%Pete_CheckWordTemplate(
    template_file = &template_file,
    inlib         = ads_act
)*/

%* create the metadata once;
%Pete_CreateMeta(
    inlib          = ads_act
  , indat          =
  , template_file  =
  , exclude_dat    = labels
  , id_var         = usubjid
  , max_list_count = 0
)

*? Sometimes the classification <one> or <multiple> is derived invalidly, check and update if required!;
*  Example: ADEX only has one observation per subject even though it should be handled as multi-observational -
*           using TABLES or LOOP similar for AE;
*  Example: ADDS might have been derived as <multiple> due to draft data where one observation appears twice -
*           finally update the data, but as interim solution set it to <one> when accessing values with {{ADDS.<varname>}};
* Remove if not needed;

DATA doctemp_data;
    SET doctemp_data;
    IF data = "ADS_ACT.ADAE" THEN id_structure="<multiple>" /*"<one>"*/;
/*    IF data = "ADS_ACT.ADDS" THEN id_structure="<one>";*/
/*    IF data = "ADS_ACT.ADEX" THEN id_structure="<multiple>";*/
RUN;


%* read in labels;
DATA doctemp_fmts;
    SET doctemp_fmts ads_act.labels;
RUN;


%* create all narratives;
%pete_wordupdate(
    id_var_select     = _ALL_/* 21651380111005 21810140383004 21810590073002*/
  , template_file     = &template_file
  , outfiles_prefix   = &outprefix
  , debug             = YES
  , shrink_multispace = YES
);

********************************************************************************************;
* create single documents;
********************************************************************************************;

%m_narratives_per_criteria(
    template       = &docfish_template,
    finalOutPrefix = &finalOutPrefix
);

%endprog();