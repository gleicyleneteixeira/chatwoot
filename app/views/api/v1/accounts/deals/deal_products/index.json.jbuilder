json.array! @deal_products do |deal_product|
  json.partial! 'api/v1/accounts/deals/deal_products/deal_product', formats: [:json], deal_product: deal_product
end
