[out:json][timeout:90][bbox:45.255,-66.085,45.285,-66.035];
(
  way["building"];
  relation["building"];
  way["highway"];
  way["natural"~"^(coastline|water|wood|scrub|grassland)$"];
  relation["natural"="water"];
  way["leisure"~"^(park|garden|playground|pitch)$"];
  relation["leisure"="park"];
  way["landuse"~"^(grass|recreation_ground|forest|cemetery)$"];
  node["highway"="crossing"];
);
out geom;
