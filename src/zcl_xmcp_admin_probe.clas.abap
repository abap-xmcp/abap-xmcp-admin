"! <p class="shorttext synchronized" lang="en">XMCP: Asks a registered server who it is</p>
"! Test function of the administration: sends the message server/discover
"! to a registered server, the same way an adapter does, and tells what
"! came back. The message changes nothing in the server.
CLASS zcl_xmcp_admin_probe DEFINITION
  PUBLIC
  FINAL
  CREATE PRIVATE.

  PUBLIC SECTION.
    TYPES:
      BEGIN OF ty_result,
        "! True when the server answered the message as an MCP server
        answers        TYPE abap_bool,
        "! Status an HTTP adapter would send
        status         TYPE i,
        server_name    TYPE string,
        server_version TYPE string,
        "! Text of the refusal; empty when the server answers
        error_text     TYPE string,
      END OF ty_result.

    "! Asks the server behind an address. Never raises.
    CLASS-METHODS ask
      IMPORTING area          TYPE csequence
                name          TYPE csequence
      RETURNING VALUE(result) TYPE ty_result.

  PRIVATE SECTION.
    CONSTANTS c_method TYPE string VALUE `server/discover`.

    CLASS-METHODS message
      RETURNING VALUE(result) TYPE string.

    CLASS-METHODS result_of
      IMPORTING response      TYPE zif_xmcp_protocol=>ty_response
      RETURNING VALUE(result) TYPE ty_result.

ENDCLASS.


CLASS zcl_xmcp_admin_probe IMPLEMENTATION.

  METHOD ask.
    result = result_of( zcl_xmcp_endpoint=>handle_registered(
                            VALUE #( method  = `POST`
                                     path    = |/{ area }/{ name }|
                                     body    = message( )
                                     headers = VALUE #( ( name  = `MCP-Protocol-Version`
                                                          value = zif_xmcp_version=>c_revision-r_2026_07_28 )
                                                        ( name  = `Mcp-Method`
                                                          value = c_method ) ) ) ) ) ##NO_TEXT.
  ENDMETHOD.

  METHOD message.
    DATA(document) = zcl_xmcp_json=>new_object( ).
    document->put_string( name  = `jsonrpc`
                          value = `2.0` ).
    document->put_number( name  = `id`
                          value = 1 ).
    document->put_string( name  = `method`
                          value = c_method ).
    DATA(meta) = document->put_object( `params` )->put_object( `_meta` ).
    meta->put_string( name  = `io.modelcontextprotocol/protocolVersion`
                      value = zif_xmcp_version=>c_revision-r_2026_07_28 ) ##NO_TEXT.
    meta->put_object( `io.modelcontextprotocol/clientCapabilities` ) ##NO_TEXT.
    result = document->to_string( ).
  ENDMETHOD.

  METHOD result_of.
    result-status = response-status.
    TRY.
        DATA(answer) = zcl_xmcp_json=>parse( response-body ).
      CATCH zcx_xmcp_error.
        " Not JSON: not the answer of an MCP server
        RETURN.
    ENDTRY.

    DATA(info) = answer->get( `result/_meta/io.modelcontextprotocol~1serverInfo` ) ##NO_TEXT.
    IF response-status = zif_xmcp_protocol=>c_status-ok AND info->exists( ) = abap_true.
      result-answers = abap_true.
      result-server_name = info->get( `name` )->as_string( ).
      result-server_version = info->get( `version` )->as_string( ).
    ELSE.
      result-error_text = answer->get( `error/message` )->as_string( ).
    ENDIF.
  ENDMETHOD.

ENDCLASS.
