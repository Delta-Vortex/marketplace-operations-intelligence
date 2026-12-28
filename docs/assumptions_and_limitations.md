# Assumptions and limitations

## Assumptions

- The promised date is the estimated delivery date shown on the order.
- Timestamps are taken as recorded. Their time zone is not documented.
- Seller handling runs from payment approval to carrier handover. It includes any time the parcel waits for collection.
- For orders with several sellers, the latest shipping deadline is used.
- A limit of 50 deliveries is a judgement. It keeps 425 of 3,095 sellers in the ranking.

## Limitations

- **Association, not cause.** The data has no carrier names, weather, strikes, stock levels or complaint reasons. Findings show where to investigate, not what caused a delay.
- **The end of the data is biased.** August 2018 looks better than it was. See [data quality](data_quality.md#selection-bias-at-the-end-of-the-data).
- **Undelivered orders are not in the late rate.** It describes orders that arrived. 1,725 more were promised before the cutoff and have no delivery recorded in the extract.
- **One delivery date per order.** For the 1,278 orders with several sellers, a delay cannot be assigned to one of them. Each is shown with the order's result.
- **Expected late orders adjust for volume and month only,** not for distance, product or carrier. A seller who ships mostly to Rio de Janeiro will look worse for that reason.
- **Reviews are not a random sample of opinions,** although 99.2% of orders have one.
- **The data is historical and anonymised.** It covers one Brazilian marketplace from 2016 to 2018, and sellers appear only as IDs.
- **Not every filter combination is tested.** See [validation](validation.md).
