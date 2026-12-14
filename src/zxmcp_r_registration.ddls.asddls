@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'XMCP: Server in the registry'
@Metadata.allowExtensions: true
define root view entity ZXMCP_R_Registration
  as select from zxmcp_server
{
      @EndUserText.label: 'Area'
  key area        as Area,
      @EndUserText.label: 'Name'
  key name        as Name,
      @EndUserText.label: 'Class'
      class_name  as ClassName,
      @EndUserText.label: 'Switched off'
      inactive    as IsInactive,
      @EndUserText.label: 'Description'
      description as Description
}
