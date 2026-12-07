enum LibrarySortOption {
  titleAsc('Judul A-Z'),
  newestFirst('Terbaru'),
  durationDesc('Durasi Terpanjang'),
  artistAsc('Artis A-Z');

  final String label;
  const LibrarySortOption(this.label);
}
