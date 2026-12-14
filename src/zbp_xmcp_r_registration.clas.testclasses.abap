"! Answers in place of the authorization of the user
CLASS ltd_authority DEFINITION FINAL FOR TESTING.

  PUBLIC SECTION.
    INTERFACES lif_authority.

    METHODS constructor
      IMPORTING allowed TYPE string.

  PRIVATE SECTION.
    "! The allowed activities, separated by blanks
    DATA allowed TYPE string.

ENDCLASS.


CLASS ltd_authority IMPLEMENTATION.

  METHOD constructor.
    me->allowed = allowed.
  ENDMETHOD.

  METHOD lif_authority~allows.
    result = xsdbool( allowed CS activity ).
  ENDMETHOD.

ENDCLASS.


"! Calls the business object the way a service does. The registry table is
"! replaced by a test double; nothing is written to the database table.
CLASS ltc_registration DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    CONSTANTS c_server_class TYPE string VALUE `ZCL_XMCP_SELFTEST_SERVER`.

    CLASS-DATA environment TYPE REF TO if_osql_test_environment.

    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.
    METHODS setup.
    METHODS teardown.

    "! Creates a server and saves
    "! @parameter result | True when the save was refused
    METHODS refused_to_create
      IMPORTING area          TYPE string DEFAULT `test`
                name          TYPE string DEFAULT `one`
                class_name    TYPE string DEFAULT c_server_class
      RETURNING VALUE(result) TYPE abap_bool.

    METHODS creates_server FOR TESTING.
    METHODS refuses_key_in_upper_case FOR TESTING.
    METHODS refuses_unusable_class FOR TESTING.
    METHODS refuses_missing_class FOR TESTING.
    METHODS changes_description_only FOR TESTING RAISING zcx_xmcp_error.
    METHODS switches_off_and_on FOR TESTING RAISING zcx_xmcp_error.
    METHODS deletes_server FOR TESTING RAISING zcx_xmcp_error.
    METHODS test_tells_who_answers FOR TESTING RAISING zcx_xmcp_error.
    METHODS test_reports_switched_off FOR TESTING RAISING zcx_xmcp_error.

ENDCLASS.


CLASS ltc_registration IMPLEMENTATION.

  METHOD class_setup.
    " The registry reads and writes the table, the business object reads the view
    environment = cl_osql_test_environment=>create( VALUE #( ( 'ZXMCP_SERVER' )
                                                             ( 'ZXMCP_R_REGISTRATION' ) ) ).
  ENDMETHOD.

  METHOD class_teardown.
    environment->destroy( ).
  ENDMETHOD.

  METHOD setup.
    environment->clear_doubles( ).
    " These tests are about the registry, not about the authorization of the tester
    lcl_authority=>replace_by( NEW ltd_authority( `01 02 06 16` ) ).
  ENDMETHOD.

  METHOD teardown.
    DATA check_of_the_user TYPE REF TO lif_authority.

    ROLLBACK ENTITIES.
    lcl_authority=>replace_by( check_of_the_user ).
  ENDMETHOD.

  METHOD refused_to_create.
    MODIFY ENTITIES OF zxmcp_r_registration
      ENTITY registration
      CREATE FIELDS ( area name classname description )
      WITH VALUE #( ( %cid        = `NEW`
                      area        = area
                      name        = name
                      classname   = class_name
                      description = `Created by a test` ) )
      FAILED DATA(failed).
    cl_abap_unit_assert=>assert_initial( failed ).

    COMMIT ENTITIES.
    result = xsdbool( sy-subrc <> 0 ).
  ENDMETHOD.

  METHOD creates_server.
    cl_abap_unit_assert=>assert_false( refused_to_create( ) ).

    DATA(entries) = zcl_xmcp_registry=>entries( ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( entries ) ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE zcl_xmcp_registry=>ty_entry( area        = `test`
                                                                               name        = `one`
                                                                               class_name  = c_server_class
                                                                               description = `Created by a test` )
                                        act = entries[ 1 ] ).
  ENDMETHOD.

  METHOD refuses_key_in_upper_case.
    cl_abap_unit_assert=>assert_true( refused_to_create( area = `Test` ) ).
    cl_abap_unit_assert=>assert_true( refused_to_create( name = `my server` ) ).
    cl_abap_unit_assert=>assert_initial( zcl_xmcp_registry=>entries( ) ).
  ENDMETHOD.

  METHOD refuses_unusable_class.
    cl_abap_unit_assert=>assert_true( refused_to_create( class_name = `ZCL_XMCP_CONTEXT` ) ).
    cl_abap_unit_assert=>assert_initial( zcl_xmcp_registry=>entries( ) ).
  ENDMETHOD.

  METHOD refuses_missing_class.
    cl_abap_unit_assert=>assert_true( refused_to_create( class_name = `` ) ).
    cl_abap_unit_assert=>assert_initial( zcl_xmcp_registry=>entries( ) ).
  ENDMETHOD.

  METHOD changes_description_only.
    DATA stored TYPE STANDARD TABLE OF zxmcp_server WITH EMPTY KEY.
    DATA known TYPE STANDARD TABLE OF zxmcp_r_registration WITH EMPTY KEY.

    stored = VALUE #( ( area = `test` name = `one` class_name = c_server_class description = `First` ) ).
    environment->insert_test_data( stored ).
    known = VALUE #( ( area = `test` name = `one` classname = c_server_class description = `First` ) ).
    environment->insert_test_data( known ).

    MODIFY ENTITIES OF zxmcp_r_registration
      ENTITY registration
      UPDATE FIELDS ( description )
      WITH VALUE #( ( area        = `test`
                      name        = `one`
                      description = `Second` ) )
      FAILED DATA(failed).
    cl_abap_unit_assert=>assert_initial( failed ).
    COMMIT ENTITIES.
    cl_abap_unit_assert=>assert_subrc( ).

    DATA(entries) = zcl_xmcp_registry=>entries( ).
    cl_abap_unit_assert=>assert_equals( exp = `Second`
                                        act = entries[ 1 ]-description ).
    cl_abap_unit_assert=>assert_equals( exp = c_server_class
                                        act = entries[ 1 ]-class_name ).
  ENDMETHOD.

  METHOD switches_off_and_on.
    DATA stored TYPE STANDARD TABLE OF zxmcp_server WITH EMPTY KEY.
    DATA known TYPE STANDARD TABLE OF zxmcp_r_registration WITH EMPTY KEY.

    stored = VALUE #( ( area = `test` name = `one` class_name = c_server_class ) ).
    environment->insert_test_data( stored ).
    known = VALUE #( ( area = `test` name = `one` classname = c_server_class ) ).
    environment->insert_test_data( known ).

    MODIFY ENTITIES OF zxmcp_r_registration
      ENTITY registration
      EXECUTE switchoff FROM VALUE #( ( area = `test`
                                        name = `one` ) )
      RESULT DATA(switched_off)
      FAILED DATA(failed).
    cl_abap_unit_assert=>assert_initial( failed ).
    cl_abap_unit_assert=>assert_true( switched_off[ 1 ]-%param-isinactive ).
    COMMIT ENTITIES.
    cl_abap_unit_assert=>assert_subrc( ).
    DATA(entries) = zcl_xmcp_registry=>entries( ).
    cl_abap_unit_assert=>assert_true( entries[ 1 ]-inactive ).

    " The view double does not follow the table double: say what the view shows now
    environment->clear_doubles( ).
    stored[ 1 ]-inactive = abap_true.
    environment->insert_test_data( stored ).
    known[ 1 ]-isinactive = abap_true.
    environment->insert_test_data( known ).

    MODIFY ENTITIES OF zxmcp_r_registration
      ENTITY registration
      EXECUTE switchon FROM VALUE #( ( area = `test`
                                       name = `one` ) )
      FAILED failed.
    cl_abap_unit_assert=>assert_initial( failed ).
    COMMIT ENTITIES.
    cl_abap_unit_assert=>assert_subrc( ).
    entries = zcl_xmcp_registry=>entries( ).
    cl_abap_unit_assert=>assert_false( entries[ 1 ]-inactive ).
  ENDMETHOD.

  METHOD deletes_server.
    DATA stored TYPE STANDARD TABLE OF zxmcp_server WITH EMPTY KEY.
    DATA known TYPE STANDARD TABLE OF zxmcp_r_registration WITH EMPTY KEY.

    stored = VALUE #( ( area = `test` name = `one` class_name = c_server_class ) ).
    environment->insert_test_data( stored ).
    known = VALUE #( ( area = `test` name = `one` classname = c_server_class ) ).
    environment->insert_test_data( known ).

    MODIFY ENTITIES OF zxmcp_r_registration
      ENTITY registration
      DELETE FROM VALUE #( ( area = `test`
                             name = `one` ) )
      FAILED DATA(failed).
    cl_abap_unit_assert=>assert_initial( failed ).
    COMMIT ENTITIES.
    cl_abap_unit_assert=>assert_subrc( ).

    cl_abap_unit_assert=>assert_initial( zcl_xmcp_registry=>entries( ) ).
  ENDMETHOD.

  METHOD test_tells_who_answers.
    zcl_xmcp_registry=>register( area       = `test`
                                 name       = `one`
                                 class_name = c_server_class ).

    MODIFY ENTITIES OF zxmcp_r_registration
      ENTITY registration
      EXECUTE test FROM VALUE #( ( area = `test`
                                   name = `one` ) )
      FAILED DATA(failed)
      REPORTED DATA(reported).
    cl_abap_unit_assert=>assert_initial( failed ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( reported-registration ) ).
    cl_abap_unit_assert=>assert_equals( exp = if_abap_behv_message=>severity-success
                                        act = reported-registration[ 1 ]-%msg->m_severity ).
  ENDMETHOD.

  METHOD test_reports_switched_off.
    zcl_xmcp_registry=>register( area       = `test`
                                 name       = `one`
                                 class_name = c_server_class ).
    zcl_xmcp_registry=>set_active( area   = `test`
                                   name   = `one`
                                   active = abap_false ).

    MODIFY ENTITIES OF zxmcp_r_registration
      ENTITY registration
      EXECUTE test FROM VALUE #( ( area = `test`
                                   name = `one` ) )
      REPORTED DATA(reported).
    " The status and the text of the refusal
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( reported-registration ) ).
    cl_abap_unit_assert=>assert_equals( exp = if_abap_behv_message=>severity-error
                                        act = reported-registration[ 1 ]-%msg->m_severity ).
  ENDMETHOD.

ENDCLASS.


"! Which activity each operation of the business object asks for
CLASS ltc_authority DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    CONSTANTS c_server_class TYPE string VALUE `ZCL_XMCP_SELFTEST_SERVER`.

    CLASS-DATA environment TYPE REF TO if_osql_test_environment.

    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.
    METHODS setup.
    METHODS teardown.

    "! The user may do the activities named here and no others
    METHODS given_activities
      IMPORTING allowed TYPE string.

    "! @parameter result | True when the creation of a server was refused
    METHODS create_is_refused
      RETURNING VALUE(result) TYPE abap_bool.

    "! @parameter result | True when the deletion of the server was refused
    METHODS delete_is_refused
      RETURNING VALUE(result) TYPE abap_bool.

    "! @parameter result | True when switching the server off was refused
    METHODS switch_off_is_refused
      RETURNING VALUE(result) TYPE abap_bool.

    "! @parameter result | True when the test of the server was refused
    METHODS test_is_refused
      RETURNING VALUE(result) TYPE abap_bool.

    METHODS create_needs_create FOR TESTING.
    METHODS delete_needs_delete FOR TESTING.
    METHODS switch_needs_change FOR TESTING.
    METHODS test_needs_execute FOR TESTING.

ENDCLASS.


CLASS ltc_authority IMPLEMENTATION.

  METHOD class_setup.
    environment = cl_osql_test_environment=>create( VALUE #( ( 'ZXMCP_SERVER' )
                                                             ( 'ZXMCP_R_REGISTRATION' ) ) ).
  ENDMETHOD.

  METHOD class_teardown.
    environment->destroy( ).
  ENDMETHOD.

  METHOD setup.
    DATA stored TYPE STANDARD TABLE OF zxmcp_server WITH EMPTY KEY.
    DATA known TYPE STANDARD TABLE OF zxmcp_r_registration WITH EMPTY KEY.

    environment->clear_doubles( ).
    stored = VALUE #( ( area = `test` name = `one` class_name = c_server_class ) ).
    environment->insert_test_data( stored ).
    known = VALUE #( ( area = `test` name = `one` classname = c_server_class ) ).
    environment->insert_test_data( known ).
  ENDMETHOD.

  METHOD teardown.
    DATA check_of_the_user TYPE REF TO lif_authority.

    ROLLBACK ENTITIES.
    lcl_authority=>replace_by( check_of_the_user ).
  ENDMETHOD.

  METHOD given_activities.
    lcl_authority=>replace_by( NEW ltd_authority( allowed ) ).
  ENDMETHOD.

  METHOD create_is_refused.
    MODIFY ENTITIES OF zxmcp_r_registration
      ENTITY registration
      CREATE FIELDS ( area name classname )
      WITH VALUE #( ( %cid      = `NEW`
                      area      = `test`
                      name      = `two`
                      classname = c_server_class ) )
      FAILED DATA(failed).
    result = xsdbool( failed IS NOT INITIAL ).
  ENDMETHOD.

  METHOD delete_is_refused.
    MODIFY ENTITIES OF zxmcp_r_registration
      ENTITY registration
      DELETE FROM VALUE #( ( area = `test`
                             name = `one` ) )
      FAILED DATA(failed).
    result = xsdbool( failed IS NOT INITIAL ).
  ENDMETHOD.

  METHOD switch_off_is_refused.
    MODIFY ENTITIES OF zxmcp_r_registration
      ENTITY registration
      EXECUTE switchoff FROM VALUE #( ( area = `test`
                                        name = `one` ) )
      FAILED DATA(failed).
    result = xsdbool( failed IS NOT INITIAL ).
  ENDMETHOD.

  METHOD test_is_refused.
    MODIFY ENTITIES OF zxmcp_r_registration
      ENTITY registration
      EXECUTE test FROM VALUE #( ( area = `test`
                                   name = `one` ) )
      FAILED DATA(failed).
    result = xsdbool( failed IS NOT INITIAL ).
  ENDMETHOD.

  METHOD create_needs_create.
    given_activities( `02 06 16` ).
    cl_abap_unit_assert=>assert_true( create_is_refused( ) ).

    ROLLBACK ENTITIES.
    given_activities( `01` ).
    cl_abap_unit_assert=>assert_false( create_is_refused( ) ).
  ENDMETHOD.

  METHOD delete_needs_delete.
    given_activities( `01 02 16` ).
    cl_abap_unit_assert=>assert_true( delete_is_refused( ) ).

    ROLLBACK ENTITIES.
    given_activities( `06` ).
    cl_abap_unit_assert=>assert_false( delete_is_refused( ) ).
  ENDMETHOD.

  METHOD switch_needs_change.
    given_activities( `01 06 16` ).
    cl_abap_unit_assert=>assert_true( switch_off_is_refused( ) ).

    ROLLBACK ENTITIES.
    given_activities( `02` ).
    cl_abap_unit_assert=>assert_false( switch_off_is_refused( ) ).
  ENDMETHOD.

  METHOD test_needs_execute.
    given_activities( `01 02 06` ).
    cl_abap_unit_assert=>assert_true( test_is_refused( ) ).

    ROLLBACK ENTITIES.
    given_activities( `16` ).
    cl_abap_unit_assert=>assert_false( test_is_refused( ) ).
  ENDMETHOD.

ENDCLASS.
