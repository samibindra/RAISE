/*******************************************************************************
 * Bayer AG
 * Study            :
 * Proj/Subst/GIAD  : 3427080 / BAY 3427080, ELINZANETANT BAY3427080 NK1-3 RA Vasomotor Symptoms
 *******************************************************************************
 *Name of program**************************************************************/
   %iniprog(name = t_ir2_endo);
/*
 * Purpose          : Listing for FDA MCC IR2
 * Programming Spec :
 * Validation Level : 1 - Verification by Review
 * SAS Version      : Linux 9.4
 *******************************************************************************
 * Pre-conditions   :
 * Post-conditions  :
 * Comments         :
 *******************************************************************************
 * Author(s)        : glimy (Victoria Aitken) / date: 28JAN2025
 * Reference prog   : /var/swan/root/bhc/3427080/21810/stat/main01/prod/analysis/pgms/t_8_3_10_adfapr_enbio.sas (emzah (Rakesh Muppidi) / date: 26JAN2024)
 ******************************************************************************/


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


** from request: "present for each subject in the respective trial who had baseline and end-of-trial endometrial biopsies;
* clarification from GCLs - include all unscheduled visits;

proc sort data=adfapr_wo_hys out=adfapr_postbase_subj nodupkey;
    by usubjid;
    * Select subjects that had a biopsy sample obtained - we will use this date for Col2 of table - Post-baseline Biopsy Assessment Date;
    * Need only subjects that have post-baseline value;
    where paramcd="BISAMPOB" and avalc="Y" and avisitn ne 5;
RUN;

%** $z_FAPAR.'BENIGEN1' [Benign Endopmetrium];
%** $z_FAPAR.'ENDHYP4Y' [Endometrial Hyperplasia 2014 Criterion];
%** $z_FAPAR.'MALNEOP1' [Malignant Neoplasm];
%** $z_FAPAR.'ENDOPOL1' [Endometrial Polyps];
proc sql;
    create table fapr_sampobtained as
    select a.*
    from adfapr_wo_hys as a
    right join adfapr_postbase_subj as b
    on a.usubjid=b.usubjid
    where a.paramcd in ('ADQENDO1' 'BENIGEN1' 'BENIGEN2' 'ENDHYP4Y' 'ENDOHYP4' 'MALNEOP1' 'MALNEOP2' 'ENDOPOL1' 'ENDOPOL2')
    order by usubjid, avisitn, paramcd, falnkid
    ;
quit;

*Check whether the biopsy sample obtained was adequate at baseline;
proc sort data=fapr_sampobtained out=adequate_subj_base(keep=usubjid) nodupkey;
    by usubjid;
    where paramcd ='ADQENDO1' and dtype="MAJCON" and avalc="Y" and avisitn=5;
RUN;

*Check whether the biopsy sample obtained was adequate post-baseline;
*Only need one adequate reader at post-baseline to keep;
proc sort data=fapr_sampobtained out=adequate_subj_postbase(keep=usubjid) nodupkey;
    by usubjid;
    where paramcd ='ADQENDO1' /*and dtype="MAJCON"*/ and avalc="Y" and avisitn ne 5;
RUN;

data fapr_majread0;
    merge fapr_sampobtained(in=a) adequate_subj_base(in=b) adequate_subj_postbase(in=c);
    by usubjid;
    if b and c;
run;

*Select 10 subjects that need to be in the listing;
*Provide data on endometrial biopsies (as noted in the table above) on the ten
subjects who were discontinued and reported as trial drug related (including the two
subjects who discontinued due to uterine bleeding).;

%mergeDat(
    baseDat = ads.adae
  , keyDat  = ads.adsl
  , by      = studyid usubjid
  , outDat  = adae0
)

* AE data of subjects with study drug related AE leading to discontinuation of study drug with post-baseline biopsy available;
PROC SQL;
  CREATE TABLE adae1 AS
  SELECT distinct usubjid, cq04cd FROM adae0
  WHERE    (usubjid in (SELECT DISTINCT usubjid from fapr_majread0) and aerel = 'Y' AND aeacn = 'DRUG WITHDRAWN' and trt01an=53)
        OR (                 aeacn = 'DRUG WITHDRAWN' AND NOT MISSING(cq04cd) and trt01an=53)
        ;
QUIT;

*Keep only ten subjects in fapr_majread dataset
** AE data of subjects with study drug related AE leading to discontinuation of study drug with post-baseline biopsy available;
data fapr_majread;
    merge fapr_majread0(in=a) adae1(in=b);
    by usubjid;
    if a and b;
RUN;

proc sort data=fapr_majread out=fapr_majread_sort;
    by studyid usubjid falnkid avisitn faevalid;
RUN;

proc transpose data=fapr_majread_sort out=fapr_read_t;
    by studyid usubjid falnkid avisitn faevalid cq04cd;
    id paramcd;
    var avalc;
run;

*separate baseline from post-baseline data in order to display in same row in output;
*only want baseline records that yielded a majority read per GCL/GSL response;
proc sort data=fapr_read_t out=fapr_base_maj(keep=studyid usubjid falnkid) nodupkey;
    by studyid usubjid;
    where avisitn=5 and missing(faevalid);
RUN;

proc sort data=fapr_read_t out=fapr_base;
    by studyid usubjid falnkid;
    where avisitn=5 and ^missing(faevalid);
RUN;

data fapr_base;
    merge fapr_base fapr_base_maj(in=a);
    by studyid usubjid falnkid;
    if a;
    length avalcbas avalpolb $200.;
    if BENIGEN1="Y" then do;
        if ^missing(BENIGEN2) then avalcbas=catx(' - ',"Benign Endometrium",propcase(BENIGEN2));
        else if missing(BENIGEN2) then avalcbas="Benign Endometrium";
    end;
    else if BENIGEN1="" and ADQENDO1="N" then avalcbas="Insufficient Tissue";
    if ENDHYP4Y="Y" then avalcbas="Endometrial Hyperplasia 2014 Criterion";
    else if ENDHYP4Y="" and ADQENDO1="N" then avalcbas="Insufficient Tissue";
    if MALNEOP1="Y" then avalcbas="Malignant Neoplasm";
    else if MALNEOP1="" and ADQENDO1="N" then avalcbas="Insufficient Tissue";
    if ENDOPOL1="Y" then do;
        avalpolb="Endometrial Polyps";
        avalcbas=catx(', ',avalcbas,avalpolb);
    end;
RUN;

data fapr_postbase fapr_majread;
    set fapr_read_t;
    where avisitn ne 5;
    length avalc avalcpol $200.;
    if BENIGEN1="Y" then do;
        if ^missing(BENIGEN2) and ^missing(FAEVALID) then avalc=catx(' - ',"Benign Endometrium",propcase(BENIGEN2));
        else avalc="Benign Endometrium";
    end;
    else if BENIGEN1="" and ADQENDO1="N" then avalc="Insufficient Tissue";
    if ENDHYP4Y="Y" then avalc="Endometrial Hyperplasia 2014 Criterion";
    else if ENDHYP4Y="" and ADQENDO1="N" then avalc="Insufficient Tissue";
    if MALNEOP1="Y" then avalc="Malignant Neoplasm";
    else if MALNEOP1="" and ADQENDO1="N" then avalc="Insufficient Tissue";
    if ENDOPOL1="Y" then do;
        avalcpol="Endometrial Polyps";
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
    merge fapr_base(rename=(falnkid=falnkbas) keep=studyid usubjid falnkid faevalid avalcbas cq04cd) fapr_postmaj(keep=studyid usubjid falnkid faevalid avisitn avalc majcon);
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
    where paramcd="BISAMPOB" /*and avalc="Y"*/ and avisitn ne 5;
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
    if ^missing(cq04cd) then _usubjid=strip(usubjid)||"***";
    else _usubjid=usubjid;
    *last dose day needed in COL1;
    lstdosdy = trtedt-randdt+1;
    UART = compress(catx("/", _usubjid, put(age, best.), ifc(race ne "", put(input(race, ??race.), x_races.), ""), put(lstdosdy,best.)));
    *Post-baseline assessment day needed in COL2;
    biopdy = biopdt-randdt+1;
    *remove records of unscheduled visits that happened before randomization;
    *Biopsy date is for post-baseline biopsies only;
    if biopdy>1;

    * add double stars to unscheduled visit biopdy;
    if avisitn ne 900000 then biopdyc=strip(put(biopdy,8.));
    else if avisitn = 900000 then biopdyc=strip(put(biopdy,8.)||"**");
    label UART = "Participant ID/Age/Race/Last Dose Day"
          BIOPDYC = "Biopsy Post-Baseline Assessment Day"
          FAEVALID = "Pathologist"
          AVALCBAS =  "Baseline Diagnosis"
          AVALC = "Post-Baseline Diagnosis"
          MAJCON = "Post-Baseline Majority Read*"
          &treat_var = "Treatment";
    format &treat_var _irtrtgrp.;
RUN;


**set titles and footnotes, create output;
%set_titles_footnotes(
    tit1         = "Table: Assessment of the Endometrium of subjects who were discontinued and reported as trial drug related (safety analysis set)"
  , ftn1         = "Only subjects without hysterectomy are considered."
  , ftn2         = "Only subjects who stopped taking the trial drug due to study-drug related AE and had available baseline and post-baseline endometrial biopsy are included."
  , ftn3         = "Race is identified as: A = Asian, B = Black, W = White, AI = American Indian or Alaska Native, NH = Native Hawaiian or Other Pacific Islander, NR = Not Reported, MUL=Multiple."
  , ftn4         = '*Majority read is listed since participating study pathologists did not meet to review slides before or during the conduct of the clinical trial as per FDA guidance "Estrogen and estrogen/progestin drug products to treat vasomotor symptoms and vulvar and vaginal atrophy symptoms - recommendations for clinical evaluation. Center for Drug Evaluation and Research (CDER), Draft Guidance. January 2003". Main diagnosis is based on majority read.'
  , ftn5         = "**Unscheduled biopsy."
  , ftn6         = "***Discontinued due to uterine bleeding."
);

proc sort data= fapr_final;
    by studyid usubjid biopdy biopdyc faevalid;
RUN;

%datalist(
    data     = fapr_final
  , page     = &treat_var
  , by       = UART BIOPDT BIOPDYC
  , var      = FAEVALID ("Individual Pathologist's Diagnosis - Subcategory" AVALCBAS AVALC) MAJCON
  , order    = studyid BIOPDT
  , freeline = first.BIOPDT
  , together = BIOPDT
  , optimal  = YES
  , hb_align = LEFT
  , hv_align = LEFT
)

/* Use  at the end of each study program */
%endprog;
