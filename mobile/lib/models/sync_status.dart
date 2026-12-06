enum SyncStatus {
  pending('pending'),
  syncing('syncing'),
  synced('synced'),
  failed('failed');

  final String value;
  const SyncStatus(this.value);

  static SyncStatus fromString(String? raw) {
    switch (raw) {
      case 'pending':
        return SyncStatus.pending;
      case 'syncing':
        return SyncStatus.syncing;
      case 'failed':
        return SyncStatus.failed;
      case 'synced':
      default:
        return SyncStatus.synced;
    }
  }
}

enum PendingAction {
  create('create'),
  update('update'),
  delete('delete');

  final String value;
  const PendingAction(this.value);

  static PendingAction? fromString(String? raw) {
    switch (raw) {
      case 'create':
        return PendingAction.create;
      case 'update':
        return PendingAction.update;
      case 'delete':
        return PendingAction.delete;
      default:
        return null;
    }
  }
}
