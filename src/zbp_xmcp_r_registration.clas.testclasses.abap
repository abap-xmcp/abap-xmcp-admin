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
  ENDMETHOD.

  METHOD teardown.
    ROLLBACK ENTITIES.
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
