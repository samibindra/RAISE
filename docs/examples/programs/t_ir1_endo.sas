/*******************************************************************************
 * Bayer AG
 * Study            :
 * Proj/Subst/GIAD  : 3427080 / BAY 3427080, ELINZANETANT BAY3427080 NK1-3 RA Vasomotor Symptoms
 *******************************************************************************
 *Name of program**************************************************************/
   %iniprog(name = t_ir1_endo);
/*
 * Purpose          : Listing for FDA MCC IR1
 * Programming Spec :
 * Validation Level : 2 - Independent Programming
 * SAS Version      : Linux 9.4
 *******************************************************************************
 * Pre-conditions   :
 * Post-conditions  :
 * Comments         :
 *******************************************************************************
 * Author(s)        : glimy (Victoria Aitken) / date: 28JAN2025
 * Reference prog   : /var/swan/root/bhc/3427080/21810/stat/main01/prod/analysis/pgms/t_8_3_10_adfapr_enbio.sas (emzah (Rakesh Muppidi) / date: 26JAN2024)
 ******************************************************************************/

*requested to add treatment group and subcategories;
options nofmterr;

DATA adfapr;
    SET a21651.adfapr
        a21652.adfapr
        a21810.adfapr;
    where parcat1 in('ENDOMETRIAL BIOPSIES' 'ENDOMETRIAL BIOPSY');
    *remove format for paramcd;
    format paramcd;
RUN;

**************************  removing subjects with hysterectomy  ***************************;
data mh_hys;
    set ads.admh;
    where mhdecod IN ('Hysterectomy' 'Hysterosalpingectomy' 'Hysterosalpingo-oophorectomy' 'Radical hysterectomy') /* hysterectomy subjects */;
RUN;

proc sql;
    create table adfapr_wo_hys as
        select *  from adfapr
        where USUBJID not in (select USUBJID from mh_hys)
        order by USUBJID, AVISITN;
QUIT;

*need trtsdt to know if unscheduled visit happened before trtsdt;
%mergeDat(
    baseDat           = adfapr_wo_hys
  , keyDat            = ads.adsl
  , outDat            = adfapr_wo_hys
  , by                = usubjid
  , dropNonKeyDatRecs = N
)

** from request: "present for each subject in the respective trial who had baseline and end-of-trial endometrial biopsies;
* clarification from GCLs - include all unscheduled visits;

proc sort data=adfapr_wo_hys out=adfapr_postbase_subj nodupkey;
    by usubjid;
    * Select subjects that had a biopsy sample obtained with at least one reader record - we will use this date for Col2 of table - Post-baseline Biopsy Assessment Date;
    * Need only subjects that have post-baseline value;
    where paramcd="ADQENDO1" and avalc="Y" and (avisitn ne 5 and adt>trtsdt);
RUN;

proc sort data=adfapr_wo_hys out=adfapr_base_subj nodupkey;
    by usubjid;
    * Select subjects that had a biopsy sample obtained at baseline with at least one reader record;
    where paramcd="ADQENDO1" and avalc="Y" and (avisitn = 5 or adt<=trtsdt);
RUN;

proc sql;
    create table fapr_majread as
    select *
    from adfapr_wo_hys
    where USUBJID in (select USUBJID from adfapr_postbase_subj)
          and USUBJID in (select USUBJID from adfapr_base_subj)
          and paramcd in ('ADQENDO1' 'BENIGEN1' 'BENIGEN2' 'ENDHYP4Y' 'ENDOHYP4' 'MALNEOP1' 'MALNEOP2' 'ENDOPOL1' 'ENDOPOL2')
    order by usubjid, avisitn, paramcd, falnkid
    ;
quit;

proc sort data=fapr_majread out=fapr_majread_sort;
    by studyid usubjid falnkid avisitn faevalid;
RUN;

proc transpose data=fapr_majread_sort out=fapr_read_t;
    by studyid usubjid falnkid avisitn faevalid adt trtsdt;
    id paramcd;
    var avalc;
run;

/*proc sort data=fapr_read_t out=fapr_base_maj(keep=studyid usubjid falnkid) nodupkey;*/
/*    by studyid usubjid;*/
/*    where (avisitn=5 or adt<=trtsdt) and missing(faevalid);*/
/*RUN;*/

proc sort data=fapr_read_t out=fapr_base;
    by studyid usubjid falnkid;
    where (avisitn=5 or adt<=trtsdt) and ^missing(faevalid);
RUN;

*keep latest baseline records;
data fapr_base_latest(keep=studyid usubjid falnkid);
    set fapr_base;
    by studyid usubjid falnkid;
    if last.usubjid;
run;

data fapr_base;
    merge fapr_base(in=a) fapr_base_latest(in=b);
    *merge fapr_base fapr_base_maj(in=a);
    by studyid usubjid falnkid;
    if a and b;
    length avalcbas avalpolb $200.;
    if BENIGEN1="Y" then do;
        if ^missing(BENIGEN2) then avalcbas=catx(' - ',"Benign Endometrium",propcase(BENIGEN2));
        else if missing(BENIGEN2) then avalcbas="Benign Endometrium";
    end;
    else if BENIGEN1="" and ADQENDO1="N" then avalcbas="Insufficient Tissue";
    if ENDHYP4Y="Y" then do;
        if ^missing(ENDOHYP4) then avalcbas=catx(' - ',"Endometrial Hyperplasia 2014 Criterion",propcase(ENDOHYP4));
        else if missing(ENDOHYP4) then avalcbas="Endometrial Hyperplasia 2014 Criterion";
    end;
    else if ENDHYP4Y="" and ADQENDO1="N" then avalcbas="Insufficient Tissue";
    if MALNEOP1="Y" then avalcbas="Malignant Neoplasm";
    else if MALNEOP1="" and ADQENDO1="N" then avalcbas="Insufficient Tissue";
    if ENDOPOL1="Y" then do;
        avalpolb=catx(' - ',"Endometrial Polyps",propcase(ENDOPOL2));
        avalcbas=catx(', ',avalcbas,avalpolb);
    end;
RUN;

data fapr_postbase fapr_majread;
    set fapr_read_t;
    where (avisitn ne 5 and adt>trtsdt) or (avisitn ne 5 and missing(faevalid));
    length avalc avalcpol $200.;
    if BENIGEN1="Y" then do;
        if ^missing(BENIGEN2) and ^missing(FAEVALID) then avalc=catx(' - ',"Benign Endometrium",propcase(BENIGEN2));
        else avalc="Benign Endometrium";
    end;
    else if BENIGEN1="" and ADQENDO1="N" then avalc="Insufficient Tissue";
    if ENDHYP4Y="Y" then do;
        if ^missing(ENDOHYP4) and ^missing(FAEVALID) then avalc=catx(' - ',"Endometrial Hyperplasia 2014 Criterion",propcase(ENDOHYP4));
        else avalc="Endometrial Hyperplasia 2014 Criterion";
    end;
    else if ENDHYP4Y="" and ADQENDO1="N" then avalc="Insufficient Tissue";
    if MALNEOP1="Y" then avalc="Malignant Neoplasm";
    else if MALNEOP1="" and ADQENDO1="N" then avalc="Insufficient Tissue";
    if ENDOPOL1="Y" then do;
        if ^missing(FAEVALID) then avalcpol=catx(' - ',"Endometrial Polyps",propcase(ENDOPOL2));
        else if missing(FAEVALID)then avalcpol="Endometrial Polyps";
        avalc=catx(', ',avalc,avalcpol);
    end;

    if ^missing(FAEVALID) then output fapr_postbase;
    else if missing(FAEVALID) then output fapr_majread;
RUN;

*merge majority read back onto post-baseline so in separate column;
proc sql;
    create table fapr_postmaj as
    select a.*, b.avalc as majcon
    from fapr_postbase as a
    left join fapr_majread as b
    on a.usubjid=b.usubjid and a.falnkid=b.falnkid
    ;
quit;

proc sort data=fapr_base;
    by studyid usubjid faevalid;
RUN;

proc sort data=fapr_postmaj;
    by studyid usubjid faevalid;
RUN;

*creates note about merging with repeats of BY variable - ok because baseline values need to be reported for every postbaseline visit;
data fapr_all;
    merge fapr_base(rename=(falnkid=falnkbas) keep=studyid usubjid falnkid faevalid avalcbas) fapr_postmaj(keep=studyid usubjid falnkid faevalid avisitn avalc majcon);
    by studyid usubjid faevalid;

    if missing(majcon) then majcon="No Majority Read";
run;

proc sort data=fapr_all;
    by studyid usubjid falnkid;
RUN;

data fapr_all;
    set fapr_all;
    by studyid usubjid falnkid;
    *only want to display majcon once per subject/biopsy day/parameter;
    if not first.falnkid and ^missing(majcon) then majcon="";
run;

*Merge back on Biopsy Sample Obtained date for COL2;
proc sort data= fapr_all;
    by studyid usubjid falnkid;
RUN;

proc sort data= adfapr_wo_hys out=biops;
    by studyid usubjid falnkid;
    where paramcd="BISAMPOB" /*and avalc="Y"*/ and (avisitn ne 5 and adt>trtsdt);
RUN;

data fapr_all2;
    merge fapr_all(in=a) biops(keep=studyid usubjid falnkid adt rename=(adt=biopdt));
    by studyid usubjid falnkid ;
    if a;
RUN;

*get ADSL variables for COL1: age, race, and last dose day (trtedt-randdt)+1;
proc sql;
    create table fapr_adsl as
    select a.*, b.race, b.age, b.&treat_var, b.trtedt, b.randdt
    from fapr_all2 as a
    left join ads.adsl as b
    on a.usubjid=b.usubjid
    where b.saffl="Y"
    ;
quit;

*Final listing dataset;
* COL1: UART;
* COL2: BIOPDY;
* COL3: FAEVALID;
* COL4a: _AVALBAS;
* COL4b: _AVALC;
* COL5: _MAJCON;

*Requested updated format for TRT01AN;
PROC FORMAT;
    VALUE _irtrtgrp
              53   = 'Elinzanetant 120 mg'
              9901 = 'Placebo - Elinzanetant 120 mg'
              ;
RUN;

data fapr_final;
    set fapr_adsl;
    length UART $40. biopdyc $10.;
    *last dose day needed in COL1;
    lstdosdy = trtedt-randdt+1;
    UART = compress(catx("/", usubjid, put(age, best.), ifc(race ne "", put(input(race, ??race.), x_races.), ""), put(lstdosdy,best.)));
    *Post-baseline assessment day needed in COL2;
    biopdy = biopdt-randdt+1;
    linebrk = compress(compress(UART||strip(put(biopdy,8.))), '','kd');
    *remove records of unscheduled visits that happened before randomization;
    *Biopsy date is for post-baseline biopsies only;
    if biopdy>1;

    * add double stars to unscheduled visit biopdy;
    if avisitn ne 900000 then biopdyc=strip(put(biopdy,8.));
    else if avisitn = 900000 then biopdyc=strip(put(biopdy,8.)||"**");
    label UART = "Participant ID/Age/Race/Last Dose Day"
          BIOPDYC = "Biopsy Post-Baseline Assessment Day"
          FAEVALID = "Pathologist"
          AVALCBAS = "Baseline Diagnosis"
          AVALC = "Post-Baseline Diagnosis"
          MAJCON = "Post-Baseline Majority Read*"
          &treat_var = "Treatment";
    format &treat_var _irtrtgrp.;
RUN;

**set titles and footnotes, create output;
%set_titles_footnotes(
    tit1         = "Table: Assessment of the Endometrium (safety analysis set) - Study $studyid$"
  , ftn1         = "Only subjects without hysterectomy are considered."
  , ftn2         = "Only subjects with baseline and at least one post-baseline measurement (adequate endometrial tissue in at least one reader) are included."
  , ftn3         = "Race is identified as: A = Asian, B = Black, W = White, AI = American Indian or Alaska Native, NH = Native Hawaiian or Other Pacific Islander, NR = Not Reported, MUL=Multiple."
  , ftn4         = '*Majority read is listed since participating study pathologists did not meet to review slides before or during the conduct of the clinical trial as per FDA guidance "Estrogen and estrogen/progestin drug products to treat vasomotor symptoms and vulvar and vaginal atrophy symptoms - recommendations for clinical evaluation. Center for Drug Evaluation and Research (CDER), Draft Guidance. January 2003". Main diagnosis is based on majority read.'
  , ftn5         = "**Unscheduled biopsy."
);

proc sort data= fapr_final;
    by studyid usubjid biopdy biopdyc faevalid;
RUN;

PROC SORT DATA = fapr_final NODUPKEY OUT = tby (KEEP = studyid);
    BY studyid;
RUN;

%datalist(
    data     = fapr_final
  , page     = studyid &treat_var
  , by       = UART linebrk BIOPDYC
  , var      = FAEVALID ("Individual Pathologist's Diagnosis - Subcategory" AVALCBAS AVALC) MAJCON
  , order    = linebrk
  , tablesby = tby
  , freeline = linebrk
  , together = UART
  , optimal  = YES
  , hb_align = LEFT
  , hv_align = LEFT
)

/* Use  at the end of each study program */
%endprog;
