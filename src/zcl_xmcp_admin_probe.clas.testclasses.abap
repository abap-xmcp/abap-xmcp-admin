"! The registry table is replaced by a test double; nothing is written to the database
CLASS ltc_probe DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    CLASS-DATA environment TYPE REF TO if_osql_test_environment.

    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.
    METHODS setup.

    METHODS tells_who_answers FOR TESTING RAISING zcx_xmcp_error.
    METHODS reports_unknown_server FOR TESTING.
    METHODS reports_switched_off_server FOR TESTING RAISING zcx_xmcp_error.
    METHODS reports_class_that_vanished FOR TESTING.

ENDCLASS.


CLASS ltc_probe IMPLEMENTATION.

  METHOD class_setup.
    environment = cl_osql_test_environment=>create( VALUE #( ( 'ZXMCP_SERVER' ) ) ).
  ENDMETHOD.

  METHOD class_teardown.
    environment->destroy( ).
  ENDMETHOD.

  METHOD setup.
    environment->clear_doubles( ).
  ENDMETHOD.

  METHOD tells_who_answers.
    zcl_xmcp_registry=>register( area       = `test`
                                 name       = `one`
                                 class_name = `ZCL_XMCP_SELFTEST_SERVER` ).

    DATA(result) = zcl_xmcp_admin_probe=>ask( area = `test`
                                              name = `one` ).
    cl_abap_unit_assert=>assert_true( result-answers ).
    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = result-status ).
    cl_abap_unit_assert=>assert_not_initial( result-server_name ).
    cl_abap_unit_assert=>assert_not_initial( result-server_version ).
    cl_abap_unit_assert=>assert_initial( result-error_text ).
  ENDMETHOD.

  METHOD reports_unknown_server.
    DATA(result) = zcl_xmcp_admin_probe=>ask( area = `test`
                                              name = `nobody` ).
    cl_abap_unit_assert=>assert_false( result-answers ).
    cl_abap_unit_assert=>assert_equals( exp = 404
                                        act = result-status ).
    cl_abap_unit_assert=>assert_equals( exp = `Unknown server: test/nobody`
                                        act = result-error_text ).
  ENDMETHOD.

  METHOD reports_switched_off_server.
    zcl_xmcp_registry=>register( area       = `test`
                                 name       = `one`
                                 class_name = `ZCL_XMCP_SELFTEST_SERVER` ).
    zcl_xmcp_registry=>set_active( area   = `test`
                                   name   = `one`
                                   active = abap_false ).

    DATA(result) = zcl_xmcp_admin_probe=>ask( area = `test`
                                              name = `one` ).
    cl_abap_unit_assert=>assert_false( result-answers ).
    cl_abap_unit_assert=>assert_equals( exp = 404
                                        act = result-status ).
  ENDMETHOD.

  METHOD reports_class_that_vanished.
    DATA rows TYPE STANDARD TABLE OF zxmcp_server WITH EMPTY KEY.
    rows = VALUE #( ( area = `test` name = `gone` class_name = `ZCL_XMCP_NO_SUCH_CLASS` ) ).
    environment->insert_test_data( rows ).

    DATA(result) = zcl_xmcp_admin_probe=>ask( area = `test`
                                              name = `gone` ).
    cl_abap_unit_assert=>assert_false( result-answers ).
    cl_abap_unit_assert=>assert_equals( exp = 500
                                        act = result-status ).
    cl_abap_unit_assert=>assert_equals( exp = `Internal error`
                                        act = result-error_text ).
  ENDMETHOD.

ENDCLASS.
