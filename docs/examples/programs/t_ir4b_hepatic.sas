/*******************************************************************************
 * Bayer AG
 * Study            :
 * Proj/Subst/GIAD  : 3427080 / BAY 3427080, ELINZANETANT BAY3427080 NK1-3 RA Vasomotor Symptoms
 *******************************************************************************
 *Name of program**************************************************************/
   %iniprog(name = t_ir4b_hepatic);
/*
 * Purpose          : FDA Mid-Cycle Communication(MCC) Request - Table 4B Hepatic
 * Programming Spec :
 * Validation Level : 1 - Verification by Review
 * SAS Version      : Linux 9.4
 *******************************************************************************
 * Pre-conditions   :
 * Post-conditions  :
 * Comments         :
 *******************************************************************************
 * Author(s)        : evmqe (Endri Elnadav) / date: 24JAN2025
 * Reference prog   :
 ******************************************************************************/

%MACRO call_inc_print( popcond           = &saf_cond.
                     , poplabel          =
                     , where             = trtemfl = 'Y'
                     , extend_adsl_var   =
                     , extend_adsl_rule  =
                     , extend_adae_var   =
                     , extend_adae_rule  =
                     , title             =
                     , ftn               = &foot_egfr_def.
                     , pool              = N
                     );

    ** Subgroup: Renal impairment (baseline eGFR (ml/min/1.73m2) category);
    DATA b_egfrn(KEEP=&subj_var. b_egfrn);
        SET ads.adlb(WHERE=(paramcd EQ 'GFRE_C' AND ablfl='Y'));
        b_egfrn = aval;
    RUN;

    ** EGFR on SWITCH Study based on CKD-EPI algorithm;
    DATA creat;
        SET ADS.ADLB;
        IF STUDYID EQ '21686';
        IF PARAMCD EQ 'CREAT';
        IF ablfl = 'Y';
    RUN;
    PROC SORT; BY &subj_var.; RUN;

    DATA creat2;
      MERGE creat    (IN = _A)
            ads.adsl (KEEP = &subj_var. race age sex) ;
      BY &subj_var.;
      IF _a;
    RUN;

    DATA creat3;
        SET creat2;
             IF sex = 'M' THEN k = 0.9;
        ELSE IF sex = 'F' THEN k = 0.7;

             IF sex = 'M' THEN a = -0.411;
        ELSE IF sex = 'F' THEN a = -0.329;

        b = -1.209;

        b_egfrn = 141 * ((MIN(aval/k, 1)) ** a)
                      * ((MAX(aval/k, 1)) ** b)
                      * (0.993            ** age);

        IF sex = 'F'                            THEN b_egfrn = b_egfrn * 1.018;
        IF race = 'BLACK OR AFRICAN AMERICAN'   THEN b_egfrn = b_egfrn * 1.159;

        KEEP usubjid b_egfrn;
    RUN;

    %* Set all;
    DATA b_egfrn2;
        SET b_egfrn
            creat3;
    RUN;
    PROC SORT; BY &subj_var.; RUN;

    /* BILI > BILU and BILI <= 1.5 BILIU */
    /* AST  > ASTU */
    DATA lb_select (KEEP = &subj_var. mildhepa);
        SET ads.adlb;
        IF ablfl = 'Y' AND PARAMCD EQ 'BILITOSP' AND NOT MISSING(aval) AND NOT MISSING(anrhi) THEN DO;
           IF aval > anrhi AND aval <= (1.5 * anrhi) THEN DO;
               mildhepa = 'Y';
               OUTPUT;
           END;
        END;
        IF ablfl = 'Y' AND PARAMCD EQ 'SGOTSP'   AND NOT MISSING(aval) AND NOT MISSING(anrhi) THEN DO;
           IF aval > anrhi THEN DO;
               mildhepa = 'Y';
               OUTPUT;
           END;
        END;
    RUN;
    PROC SORT NODUPKEY; BY &subj_var.; RUN;

    %mergeDat(baseDat = ads.adsl, keyDat = b_egfrn2,  outDat = adsl, by = &subj_var.)
    %mergeDat(baseDat =     adsl, keyDat = lb_select, outDat = adsl, by = &subj_var.)
    %mergeDat(baseDat = ads.adae, keyDat = b_egfrn2,  outDat = adae, by = &subj_var.)
    %mergeDat(baseDat =     adae, keyDat = lb_select, outDat = adae, by = &subj_var.)


    %load_ads_dat(adsl_view, adsDomain = adsl, adsLib = WORK,  where     = &popcond.)
    %load_ads_dat(adae_view, adsDomain = adae, adsLib = WORK, adslWhere = &popcond., where = &where.)

    %extend_data(indat = adsl_view, outdat = adsl_ext, var = &extend_adsl_var., extend_rule = &extend_adsl_rule.)
    %extend_data(indat = adae_view, outdat = adae_ext, var = &extend_adae_var., extend_rule = &extend_adae_rule.)


    %incidence_print(
        data        = adae_ext
      , data_n      = adsl_ext
      , var         = aebodsys aedecod
      , triggercond = not missing(aedecod)
      , sortorder   = alpha
      , evlabel     = &evlabel.
      , anytxt      = &anytxt.
      , outdat      = ae_soc_pt
      , together    =
    )

    %IF &pool = Y %THEN %DO;
         %set_titles_footnotes(
             tit1 = "Table: &title.: number of subjects by primary system organ class and preferred term by integrated analysis treatment group &poplabel."
           , ftn1 = "Adverse events (AEs) are sorted by alphabetical order of the MedDRA classification."
           , ftn2 = "A subject is counted only once within each primary SOC and preferred term. A subject may be counted in more than one row."
           , ftn3 = "Mantel-Haenszel risk difference between EZN 120 mg (week 1-12) and Placebo (week 1-12) stratified by study."
           , ftn4 = "CI = Confidence Interval, N = number of subjects. Percentages are calculated relative to the respective treatment group."
           , ftn5 = "&foot_rr_min5."
           , ftn6 = "&ftn"
         )
    %END;
    %ELSE %DO;
         %set_titles_footnotes(
             tit1 = "Table: &title.: number of subjects by primary system organ class and preferred term by treatment group &poplabel."
           , ftn1 = "Adverse events (AEs) are sorted by alphabetical order of the MedDRA classification."
           , ftn2 = "A subject is counted only once within each primary SOC and preferred term. A subject may be counted in more than one row."
           , ftn3 = "CI = Confidence Interval, N = number of subjects. Percentages are calculated relative to the respective treatment group."
           , ftn4 = "&foot_rr_min5."
           , ftn5 = "&ftn"
         )
    %END;

        ** Risk difference between EZN 120 mg (week 1-12) and Placebo (week 1-12) is stratified by study using Mantel-Haenszel test.: active = &trt_ezn_12., compare = &trt_pla_12.;
        ** For the risk ratio, a treatment-arm-size adjusted zero cell correction with zero term = 0.5 was applied.: Default values: correction_type = stratum_size, zero_term = 0.5;
        ** If the number of subjects with an event is zero in both treatment groups in one study, that study will be excluded from the calculation of risk difference, risk ratio and p-values for heterogeneity: zero_exclusion = YES;
        %m_wrap_risk_difference(
            indat          = ae_soc_pt
          , indat_adsl     = adsl_ext
          , m_all_subjects = inc_pat
          , active         = &trt_ezn_12.
          , compare        = &trt_pla_12.
        )
%MEND;

PROC FORMAT;
    VALUE _trtgrp_temp
              1 = 'Elinzanetant'
              2 = 'Placebo'
              ;
run;

%LET trt_ezn_12   = 1;
%LET trt_pla_12   = 2;

%LET extend_var_disp_12  = trt01an @FORMAT=_trtgrp_temp. LABEL = "IA treatment group";
%LET extend_rule_disp_12 = trt01an in (53)             # &trt_ezn_12.
                         @ trt01an in (9901)           # &trt_pla_12.;
%LET extend_rule_adae_12 = (trt01an in (53)   and aphase = 'Week 1-12') # &trt_ezn_12
                         @ (trt01an in (9901) and aphase = 'Week 1-12') # &trt_pla_12;


%*** Special Rules only FOR OASIS 3 !!!!!!;
%LET extend_var_disp_52  = trt01an @FORMAT=_trtgrp_temp. LABEL = "IA treatment group";
%LET extend_rule_disp_52 = trt01an in (53)             # &trt_ezn_12.
                         @ trt01an in (9901)           # &trt_pla_12.;
%LET extend_rule_adae_52 = (trt01an in (53)   and NOT MISSING(aphase) ) # &trt_ezn_12
                         @ (trt01an in (9901) and NOT MISSING(aphase) ) # &trt_pla_12;

%let mosto_param_class = trt01an;

%* Table 10: Safety analyses for subjects with mild hepatic impairment in SWITCH-1 (Study 21686);
%call_inc_print(  popcond           = &saf_cond. AND mildhepa = 'Y' AND studyid = '21686'
                , poplabel          = %str((safety analysis set) - SWITCH-1 (Study 21686))
                , where             = trtemfl = 'Y'
                , extend_adsl_var   = &extend_var_disp_12.
                , extend_adsl_rule  = &extend_rule_disp_12.
                , extend_adae_var   = &extend_var_disp_12.
                , extend_adae_rule  = &extend_rule_adae_12.
                , title             = Treatment-emergent adverse events up to week 12 in participants with mild hepatic impairment
                , ftn               = &foot_mildhepa_def.
                );

%* Table 11: Safety analyses for subjects with mild hepatic impairment in OASIS 1 (Study 21651);
%call_inc_print(  popcond           = &saf_cond. AND mildhepa = 'Y' AND studyid = '21651'
                , poplabel          = %str((safety analysis set) - OASIS 1 (Study 21651))
                , where             = trtemfl = 'Y'
                , extend_adsl_var   = &extend_var_disp_12.
                , extend_adsl_rule  = &extend_rule_disp_12.
                , extend_adae_var   = &extend_var_disp_12.
                , extend_adae_rule  = &extend_rule_adae_12.
                , title             = Treatment-emergent adverse events up to week 12 in participants with mild hepatic impairment
                , ftn               = &foot_mildhepa_def.
                );

%* Table 12: Safety analyses for subjects with mild hepatic impairment in OASIS 2 (Study 21652);
%call_inc_print(  popcond           = &saf_cond. AND mildhepa = 'Y' AND studyid = '21652'
                , poplabel          = %str((safety analysis set) - OASIS 2 (Study 21652))
                , where             = trtemfl = 'Y'
                , extend_adsl_var   = &extend_var_disp_12.
                , extend_adsl_rule  = &extend_rule_disp_12.
                , extend_adae_var   = &extend_var_disp_12.
                , extend_adae_rule  = &extend_rule_adae_12.
                , title             = Treatment-emergent adverse events up to week 12 in participants with mild hepatic impairment
                , ftn               = &foot_mildhepa_def.
                );

%* Table 13: Safety analyses for subjects with mild hepatic impairment in OASIS 3 (Study 21810);
%call_inc_print(  popcond           = &saf_cond. AND mildhepa = 'Y' AND studyid = '21810'
                , poplabel          = %str((safety analysis set) - OASIS 3 (Study 21810))
                , where             = trtemfl = 'Y'
                , extend_adsl_var   = &extend_var_disp_52.
                , extend_adsl_rule  = &extend_rule_disp_52.
                , extend_adae_var   = &extend_var_disp_52.
                , extend_adae_rule  = &extend_rule_adae_52.
                , title             = Treatment-emergent adverse events up to week 52 in participants with mild hepatic impairment
                , ftn               = &foot_mildhepa_def.
                );
%* Table 14: Pooled safety analyses for subjects with mild hepatic impairment in the SWITCH-1, OASIS 1, OASIS 2 and OASIS 3 studies;
%call_inc_print(  popcond           = &saf_cond. AND mildhepa = 'Y' AND studyid IN ('21686' '21651' '21652' '21810' )
                , poplabel          = %str((safety analysis set) - SWITCH-1, OASIS 1, OASIS 2, and OASIS 3)
                , where             = trtemfl = 'Y'
                , extend_adsl_var   = &extend_var_disp_12.
                , extend_adsl_rule  = &extend_rule_disp_12.
                , extend_adae_var   = &extend_var_disp_12.
                , extend_adae_rule  = &extend_rule_adae_12.
                , title             = Treatment-emergent adverse events up to week 12 in participants with mild hepatic impairment
                , ftn               = &foot_mildhepa_def.
                , pool              = Y
                );




%endprog;