# Download ERA5 Job


In this notebook, we’ll define the general purpose Python function that
calls the CDS API to retrieve data from the ERA5 dataset. It’s
thankfully a common function that is reusable and has been implemented
by several folks, so we’ll just take that and adapt it.

``` python
from typing import Dict, Any
from pyprojroot import here
from pathlib import Path
import cdsapi

def download_era5(
    request_dict: Dict[str, Any],
    output_dir: Path = here() / "data" / "intermediates" / "download_era5_nb",
    dry_run: bool = True
    ) -> str:
    """
    Downloads ERA5 data from the CDS API based on the provided request parameters.
    """
    request_dict = request_dict.copy()

    dataset = request_dict.pop("dataset")
    
    output_dir.mkdir(parents=True, exist_ok=True)
    output_file = Path(output_dir) / f'{request_dict["country"]}_{dataset}_{request_dict["variable"]}_{request_dict["year"]}-{request_dict["month"]}.grib'
 
    assert output_file.parent.exists(), f"Output directory {output_file.parent} does not exist."
    
    # process the country to a bounding box
    box = get_country_bbox(request_dict["country"])
    request_dict["area"] = box
    request_dict.pop("country")

    # add the correct number of days
    import calendar
    days_in_month = calendar.monthrange(
        int(request_dict["year"]),
        int(request_dict["month"])
    )[1]

    request_dict["day"] = [str(d).zfill(2) for d in range(1, days_in_month + 1)]

    print(f"Request: {request_dict} to {output_file}")
    
    if not dry_run:
        print(f"Downloading data for {dataset} {request_dict['variable']} {request_dict['year']}-{request_dict['month']} to {output_file}")
        
        if output_file.exists():
            print("File exists. Nothing to do.")
            return str(output_file)
        client = cdsapi.Client()
        client.retrieve(dataset, request_dict, str(output_file))

        assert output_file.exists(), f"Failed to download data for {dataset} {request_dict['variable']} {request_dict['year']}-{request_dict['month']}"

        return str(output_file)
    else:
        print(f"Ran dry run for {dataset} {request_dict['variable']} {request_dict['year']}-{request_dict['month']}")
        output_file.touch()
        return str(output_file)
```

In addition, we’ll need a convenience function to fetch the bounding box
for each given country code, which is provided by the
`countryboundingboxes` package:

``` python
from country_bounding_boxes import country_subunits_by_iso_code

def get_country_bbox(iso_code: str) -> list:
    """
    Returns the bounding box for a given country code in the format (lon_min, lat_min, lon_max, lat_max).
    """
    box = [x.bbox for x in country_subunits_by_iso_code(iso_code)].pop()
    return [box[3], box[0], box[1], box[2]]
```

And finally here is the execution itself:

``` python
request = {
    "country": country,
    "dataset": dataset,
    "variable": variable,
    "year": str(year),
    "month": str(month),
    #"day": [str(d).zfill(2) for d in day],
    "time": time,
    "data_format": data_format,
    "download_format": download_format,
    "product_type": "reanalysis"
}

import datetime
import os
now = datetime.datetime.now()
print(f"Starting download at {now}, PID: {os.getpid()}")
print(request)
result = download_era5(request, output_dir=here() / "data" / "intermediates" / "download_era5_nb", dry_run=False)
end = datetime.datetime.now()
print(f"Finished download at {end}, took {end - now}")
print("Final result:", result)
```

    Starting download at 2026-08-31 14:40:43.870247, PID: 287424
    {'country': 'NPL', 'dataset': 'reanalysis-era5-single-levels', 'variable': '10m_v_component_of_wind', 'year': '2024', 'month': '03', 'time': ['00:00', '01:00', '02:00', '03:00', '04:00', '05:00', '06:00', '07:00', '08:00', '09:00', '10:00', '11:00', '12:00', '13:00', '14:00', '15:00', '16:00', '17:00', '18:00', '19:00', '20:00', '21:00', '22:00', '23:00'], 'data_format': 'grib', 'download_format': 'unarchived', 'product_type': 'reanalysis'}
    Request: {'variable': '10m_v_component_of_wind', 'year': '2024', 'month': '03', 'time': ['00:00', '01:00', '02:00', '03:00', '04:00', '05:00', '06:00', '07:00', '08:00', '09:00', '10:00', '11:00', '12:00', '13:00', '14:00', '15:00', '16:00', '17:00', '18:00', '19:00', '20:00', '21:00', '22:00', '23:00'], 'data_format': 'grib', 'download_format': 'unarchived', 'product_type': 'reanalysis', 'area': [30.3875, 80.0516601563, 26.3603027344, 88.1615234375], 'day': ['01', '02', '03', '04', '05', '06', '07', '08', '09', '10', '11', '12', '13', '14', '15', '16', '17', '18', '19', '20', '21', '22', '23', '24', '25', '26', '27', '28', '29', '30', '31']} to /work/data/intermediates/download_era5_nb/NPL_reanalysis-era5-single-levels_10m_v_component_of_wind_2024-03.grib
    Downloading data for reanalysis-era5-single-levels 10m_v_component_of_wind 2024-03 to /work/data/intermediates/download_era5_nb/NPL_reanalysis-era5-single-levels_10m_v_component_of_wind_2024-03.grib

    2026-08-31 14:40:44,863 INFO Request ID is e1475b48-a836-4580-897b-8131a5e96d8b
    2026-08-31 14:40:44,979 INFO status has been updated to accepted
    2026-08-31 22:53:10,804 INFO status has been updated to running
    2026-08-31 22:55:11,246 INFO status has been updated to accepted
    2026-08-31 23:05:13,139 INFO status has been updated to running
    2026-08-31 23:07:13,624 INFO status has been updated to successful

    533d5c7869d86c3eba5df95b9cc27ddb.grib:   0%|          | 0.00/822k [00:00<?, ?B/s]

    Finished download at 2026-08-31 23:07:16.195390, took 8:26:32.325143
    Final result: /work/data/intermediates/download_era5_nb/NPL_reanalysis-era5-single-levels_10m_v_component_of_wind_2024-03.grib
