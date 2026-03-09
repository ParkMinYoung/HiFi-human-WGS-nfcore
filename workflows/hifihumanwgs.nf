/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    WORKFLOW DISPATCHER - Singleton / Family
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

include { SINGLETON } from './singleton'
// Temporarily disable family workflow for singleton testing
// include { FAMILY    } from './family'

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    MAIN WORKFLOW - Workflow type에 따라 dispatcher
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

workflow HIFIHUMANWGS {

    take:
    ch_samplesheet // channel: samplesheet read in from --input

    main:

    // Workflow type에 따라 분기
    // params.workflow: 'singleton' (default) or 'family' (TODO)
    // Temporarily disable family workflow for singleton testing
    // if (params.workflow == 'family') {
    //     FAMILY(ch_samplesheet)
    // } else {
        SINGLETON(ch_samplesheet)
    // }

    emit:
    // Singleton workflow only (family temporarily disabled)
    multiqc_report = SINGLETON.out.multiqc_report
    versions       = SINGLETON.out.versions
}

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    THE END
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/
