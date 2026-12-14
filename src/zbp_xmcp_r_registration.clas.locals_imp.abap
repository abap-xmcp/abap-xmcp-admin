"! Handler of the entity Registration
CLASS lhc_registration DEFINITION INHERITING FROM cl_abap_behavior_handler.

  PRIVATE SECTION.
    CONSTANTS c_messages TYPE symsgid VALUE 'ZXMCP_ADMIN'.

    TYPES ty_keys TYPE TABLE FOR READ IMPORT zxmcp_r_registration.
    TYPES ty_rows TYPE TABLE FOR READ RESULT zxmcp_r_registration.

    METHODS get_global_authorizations FOR GLOBAL AUTHORIZATION
      IMPORTING REQUEST requested_authorizations FOR registration RESULT result.

    METHODS switchoff FOR MODIFY
      IMPORTING keys FOR ACTION registration~switchoff RESULT result.

    METHODS switchon FOR MODIFY
      IMPORTING keys FOR ACTION registration~switchon RESULT result.

    METHODS test FOR MODIFY
      IMPORTING keys FOR ACTION registration~test.

    METHODS checkentry FOR VALIDATE ON SAVE
      IMPORTING keys FOR registration~checkentry.

    "! Marks the servers as switched off or on and returns them as they are then
    METHODS switched
      IMPORTING keys          TYPE ty_keys
                inactive      TYPE abap_boolean
      RETURNING VALUE(result) TYPE ty_rows.

ENDCLASS.


CLASS lhc_registration IMPLEMENTATION.

  METHOD get_global_authorizations.
    " Nothing is refused here: every user who may call the service may
    " maintain the registry. An authorization object of its own is planned.
    RETURN.
  ENDMETHOD.

  METHOD switchoff.
    result = VALUE #( FOR row IN switched( keys     = CORRESPONDING #( keys )
                                           inactive = abap_true )
                      ( %tky   = row-%tky
                        %param = row ) ).
  ENDMETHOD.

  METHOD switchon.
    result = VALUE #( FOR row IN switched( keys     = CORRESPONDING #( keys )
                                           inactive = abap_false )
                      ( %tky   = row-%tky
                        %param = row ) ).
  ENDMETHOD.

  METHOD switched.
    MODIFY ENTITIES OF zxmcp_r_registration IN LOCAL MODE
      ENTITY registration
      UPDATE FIELDS ( isinactive )
      WITH VALUE #( FOR key IN keys
                    ( %tky       = key-%tky
                      isinactive = inactive ) ).

    READ ENTITIES OF zxmcp_r_registration IN LOCAL MODE
      ENTITY registration
      ALL FIELDS WITH CORRESPONDING #( keys )
      RESULT result.
  ENDMETHOD.

  METHOD test.
    LOOP AT keys ASSIGNING FIELD-SYMBOL(<key>).
      DATA(answer) = zcl_xmcp_admin_probe=>ask( area = <key>-area
                                                name = <key>-name ).
      IF answer-answers = abap_true.
        APPEND VALUE #( %tky = <key>-%tky
                        %msg = new_message( id       = c_messages
                                            number   = '002'
                                            severity = if_abap_behv_message=>severity-success
                                            v1       = <key>-area
                                            v2       = <key>-name
                                            v3       = answer-server_name
                                            v4       = answer-server_version ) )
               TO reported-registration.
        CONTINUE.
      ENDIF.

      APPEND VALUE #( %tky = <key>-%tky
                      %msg = new_message( id       = c_messages
                                          number   = '003'
                                          severity = if_abap_behv_message=>severity-error
                                          v1       = <key>-area
                                          v2       = <key>-name
                                          v3       = |{ answer-status }| ) )
             TO reported-registration.
      IF answer-error_text IS NOT INITIAL.
        APPEND VALUE #( %tky = <key>-%tky
                        %msg = new_message_with_text( severity = if_abap_behv_message=>severity-error
                                                      text     = answer-error_text ) )
               TO reported-registration.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD checkentry.
    READ ENTITIES OF zxmcp_r_registration IN LOCAL MODE
      ENTITY registration
      FIELDS ( area name classname ) WITH CORRESPONDING #( keys )
      RESULT DATA(rows).

    LOOP AT rows ASSIGNING FIELD-SYMBOL(<row>).
      " The registry would store another key than the one entered here
      IF <row>-area <> to_lower( condense( <row>-area ) ) OR <row>-name <> to_lower( condense( <row>-name ) ).
        APPEND VALUE #( %tky = <row>-%tky ) TO failed-registration.
        APPEND VALUE #( %tky          = <row>-%tky
                        %element-area = if_abap_behv=>mk-on
                        %element-name = if_abap_behv=>mk-on
                        %msg          = new_message( id       = c_messages
                                                     number   = '001'
                                                     severity = if_abap_behv_message=>severity-error ) )
               TO reported-registration.
        CONTINUE.
      ENDIF.

      IF <row>-classname IS INITIAL.
        APPEND VALUE #( %tky = <row>-%tky ) TO failed-registration.
        APPEND VALUE #( %tky               = <row>-%tky
                        %element-classname = if_abap_behv=>mk-on
                        %msg               = new_message( id       = c_messages
                                                          number   = '004'
                                                          severity = if_abap_behv_message=>severity-error ) )
               TO reported-registration.
        CONTINUE.
      ENDIF.

      TRY.
          zcl_xmcp_registry=>check( area       = CONV #( <row>-area )
                                    name       = CONV #( <row>-name )
                                    class_name = CONV #( <row>-classname ) ).
        CATCH zcx_xmcp_error INTO DATA(refused).
          APPEND VALUE #( %tky = <row>-%tky ) TO failed-registration.
          APPEND VALUE #( %tky = <row>-%tky
                          %msg = new_message_with_text( severity = if_abap_behv_message=>severity-error
                                                        text     = refused->text ) )
                 TO reported-registration.
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.


"! Saver of the behaviour: hands the changes to the registry
CLASS lsc_registration DEFINITION INHERITING FROM cl_abap_behavior_saver.

  PROTECTED SECTION.
    METHODS save_modified REDEFINITION.

ENDCLASS.


CLASS lsc_registration IMPLEMENTATION.

  METHOD save_modified.
    TRY.
        LOOP AT delete-registration ASSIGNING FIELD-SYMBOL(<deleted>).
          zcl_xmcp_registry=>unregister( area = CONV #( <deleted>-area )
                                         name = CONV #( <deleted>-name ) ).
        ENDLOOP.

        LOOP AT create-registration ASSIGNING FIELD-SYMBOL(<created>).
          zcl_xmcp_registry=>register( area        = CONV #( <created>-area )
                                       name        = CONV #( <created>-name )
                                       class_name  = CONV #( <created>-classname )
                                       description = CONV #( <created>-description ) ).
        ENDLOOP.

        " Every field carries its current value; %control marks the changed ones
        LOOP AT update-registration ASSIGNING FIELD-SYMBOL(<updated>).
          IF <updated>-%control-classname = if_abap_behv=>mk-on OR <updated>-%control-description = if_abap_behv=>mk-on.
            zcl_xmcp_registry=>register( area        = CONV #( <updated>-area )
                                         name        = CONV #( <updated>-name )
                                         class_name  = CONV #( <updated>-classname )
                                         description = CONV #( <updated>-description ) ).
          ENDIF.
          IF <updated>-%control-isinactive = if_abap_behv=>mk-on.
            zcl_xmcp_registry=>set_active( area   = CONV #( <updated>-area )
                                           name   = CONV #( <updated>-name )
                                           active = xsdbool( <updated>-isinactive = abap_false ) ).
          ENDIF.
        ENDLOOP.

      CATCH zcx_xmcp_error INTO DATA(refused).
        " The validation checks the same rules before the save: a programming error
        RAISE SHORTDUMP refused.
    ENDTRY.
  ENDMETHOD.

ENDCLASS.
