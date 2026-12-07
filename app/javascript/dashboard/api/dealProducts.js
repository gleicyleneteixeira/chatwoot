/* global axios */
import ApiClient from './ApiClient';

class DealProductsAPI extends ApiClient {
  constructor() {
    super('deals', { accountScoped: true });
  }

  get(dealId) {
    return axios.get(`${this.url}/${dealId}/deal_products`);
  }

  create(dealId, data) {
    return axios.post(`${this.url}/${dealId}/deal_products`, {
      deal_product: data,
    });
  }

  delete(dealId, id) {
    return axios.delete(`${this.url}/${dealId}/deal_products/${id}`);
  }
}

export default new DealProductsAPI();
