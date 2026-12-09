import FeatureReaderCore

/// Generic only at the ownership boundary: tests carry a model, iOS carries the adapter that
/// owns the live publication and its model. Reader decisions never inspect a Readium object.
enum EpubPublicationState<Publication> {
    case Loading
    case Ready(publication: Publication)
    case Error(failure: ReaderOpenFailure)
}
extension EpubPublicationState: Sendable where Publication: Sendable {}
extension EpubPublicationState: Equatable where Publication: Equatable {}
extension EpubPublicationState: Hashable where Publication: Hashable {}
