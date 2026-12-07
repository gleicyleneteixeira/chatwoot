json.array! @products do |product|
  json.partial! 'api/v1/accounts/products/product', formats: [:json], product: product
end
