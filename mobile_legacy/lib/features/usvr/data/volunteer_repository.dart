import '../../ovam/data/models.dart' show PageResult;
import 'models.dart';

/// Module 2.16 (docs/contracts/usvr.md). Implemented by MockVolunteerRepository and ApiVolunteerRepository.
abstract interface class VolunteerRepository {
  Future<PageResult<Opportunity>> browse({BrowseFilters filters = const BrowseFilters(), int page = 1});
  Future<PageResult<Opportunity>> mine({OpportunityStatus? status, int page = 1});
  Future<PageResult<Opportunity>> adminList({OpportunityStatus? status, int page = 1});
  Future<Opportunity> get(String id);
  Future<Opportunity> create(OpportunityInput input, {required String clientRequestId});
  Future<Opportunity> update(String id, OpportunityInput input, {required int expectedVersion});
  Future<Opportunity> cancel(String id, String reason);
  Future<Opportunity> complete(String id, Map<String, int> attendance);
  Future<PageResult<Application>> applications(String opportunityId, {int page = 1});
  Future<Application> apply(String opportunityId, ApplicationInput input, {required String clientRequestId});
  Future<PageResult<Application>> myApplications({ApplicationStatus? status, int page = 1});
  Future<Application> accept(String applicationId, {bool confirmOverCapacity = false});
  Future<Application> reject(String applicationId, {String? reason});
  Future<Application> withdraw(String applicationId);
}
